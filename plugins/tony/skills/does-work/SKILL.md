---
name: does-work
description: "Use when asked to act on change requests left by a reviewing agent (often invoked with tony:reviews-work) in a spec or plan doc's Changelog. Waits on a shell watcher (seconds of lag, no polling turns), applies each request item by item, keeps working past blockers, and signals the reviewer through a .turn file. When the spec is ready it pre-checks for existing work, writes the plan, and works the plan's review loop until the plan is ready. It implements the plan only when the user also says 'execute plan'. Works with any agent as Worker or Reviewer. Triggers: 'apply the review changes and wait for more', 'does:work', 'work through the changelog on this doc'."
---

# Does Work (tony:does-work)

Companion to `tony:reviews-work`. The reviewer leaves change requests in a spec or plan doc's
Changelog. This skill waits for them, applies them in the doc, and hands back. It carries the work
from spec review through writing and reviewing the plan. It implements the plan only in
execute-plan mode. Run it when the reviewer's requests exist or are about to, so it waits first and
writes nothing up front.

**First, read `../../shared/work-loop/loop.md`** (resolve this skill's real path with `realpath`
first, since skill directories can be symlinks). It defines the doc
header, the `.turn` file, waiting, nudging, the Changelog format, per-item hand-off, blockers and
the ready marker. This skill only adds the Worker's part. Your role is `Worker`.

## Phases and stop conditions

1. **Spec loop:** apply the reviewer's requests until the spec is ready.
2. **Plan loop:** pre-check, write the plan, then run the same loop on the plan until it is ready.
3. **Execution, only in execute-plan mode.** Read `references/execute-plan.md` then, and not before.

A spec being ready is a phase change, not a stop. The skill ends only when:

1. **The plan is ready and execute-plan mode is off.** Report the plan path and stop. Write no code.
2. **Execute-plan mode is on and the plan is executed and its PR is open,** or the run is blocked
   (see the reference). Report the result.
3. **The reviewer went quiet:** `STALLED` again after one nudge and its grace period, or the **Quiet limit** in `loop.md` passes (2 hours by the clock, 8 hours while waiting on a human).
   Say which phase you are in and the state of each doc.

**Execute-plan mode is on only when the user's request says "execute plan"** (for example
`/tony:does-work <doc> then execute plan`). "Start the plan", "do the plan" and "keep going" do not
turn it on. When in doubt, it is off.

## When a doc is ready

- **Spec ready:** `.turn` says `Done`, and the newest `Reviewer` entry contains `READY` (or clearly
  says approved). The reviewer also sets `Status: Ready for planning`.
- **Plan ready to execute:** all three hold.
  1. `.turn` says `Done` and the newest `Reviewer` entry **in the plan** contains `READY`. A spec's
     `READY` does not count.
  2. The plan's `Status:` is `Ready for implementation`. If the reviewer wrote `READY` but not the
     line, update it and note that in a `Worker` entry.
  3. No unfinished content: no `Plan creation in progress`, no `TBD` or `TODO`, no steps that only
     describe code instead of showing it. If any exist, fill them in, hand back with a `Worker`
     entry listing what you filled in, and keep looping. Do the same check before every hand-back
     on a plan, so the reviewer never spends a round on it.

  When all three hold, **clean up before you stop or execute:** delete the plan's `.turn` file and
  any `.turn` file left for its spec (same `<MM-DD>-<ticket>` prefix, in the spec's directory).
  Their heartbeats exit by themselves when the file is gone. Delete nothing else.

## Process

1. **Wait first.** Run the watcher for role `Worker` on the doc's `.turn` file (a missing file is
   waited on). Do not edit anything yet.
2. **On each result,** per the table in `loop.md`:
   - `YOUR_MOVE`: go to step 3.
   - `ANSWERED`: write `Worker` to the `.turn` file, restart the heartbeat, and resume the blocked
     items (step 3).
   - `DONE`: the doc is ready. Spec: go to **Next phase**. Plan: check the three conditions. If they
     all hold, stop (mode off) or read `references/execute-plan.md` (mode on). Then delete the
     `.turn` file.
   - `STALLED` or `NOCHANGE`: follow `loop.md`.
3. **Apply the requests.** The watcher started the heartbeat on `YOUR_MOVE`. Start it yourself only
   after `ANSWERED`. Read only the Reviewer entries newer than the last
   one you saw. Open one `Worker` entry with a numbered list mirroring the requested items. Apply
   each item to the doc itself (content, structure, whatever was asked), mark `DONE(n)` in your
   entry, and for 2 or more items write `Both:<n>` to the `.turn` file after each. An item you
   cannot finish becomes `BLOCKED(Qn)`. Keep going with the rest.
4. **Hand back.** Bump `Revision:`, set `Waiting on: Reviewer`, end the entry with `Your move:
   Reviewer.`, and stage each doc you edited: `git -C <repo> add <doc path>`, exact paths, never
   `-A` or `.`. Stage after every hand-back, including the plan file when first created. Never
   stage `.turn` files. Write `Reviewer` to the `.turn` file last. If nothing unblocked is left but
   questions are open, follow the Blockers section of `loop.md`. Then go back to step 1.

## Next phase: spec ready, write the plan

1. **Pre-check for existing work before creating anything.**
   - Search by ticket key (`<ticket>[-pr<N>]`), ignoring the date prefix, in the planning repo's
     `docs/specs/`, `docs/plans/` and `archived/` (or the repo's equivalents). Also read the
     spec's Changelog for a `PLAN:` path, and look for an existing `.turn` file with that key.
   - **Match found:** reuse and update it. Do not create a new file. If it is `Implemented` or
     archived, tell the user and ask before reopening it (as `vN.1`). If several match, list them
     and ask which one.
   - **No match:** continue.
   - Record the result in the Changelog entry in one line: `Pre-check: reusing <path>` or
     `Pre-check: nothing found, created new`.
2. **Pick the plan path** (follow the repo's convention, for example a `plans/` directory beside
   `specs/`, otherwise beside the spec with a `-plan` suffix). Resolve it to an absolute path.
3. **Create a placeholder plan file** with only the heading and these header lines:

   ```markdown
   # <Feature name> Implementation Plan

   Status: Plan creation in progress
   Revision: v1
   Waiting on: Worker
   ```

4. **Create the plan's `.turn` file** (state `Worker`, in the plan's directory, named after the
   plan's own date-and-ticket prefix) and start its heartbeat. Then **log both paths in the spec's
   Changelog:** a `Worker` entry with `PLAN: /abs/path/to/plan.md TURN: /abs/path/to/plan.turn -
   plan creation in progress.` The reviewer finds the plan from the `TURN:` path.
5. **Write the plan into that file.** Use `superpowers:writing-plans` if available and save to the
   path from step 2. That skill ends by asking which execution approach to use. Ignore that prompt
   and do not stop or ask: go straight to step 6 in the same turn. Otherwise write it directly: clear phases, concrete file targets, a
   verification strategy, nothing left open for the implementer. Carry unanswered open questions
   from the spec forward, and mark dependent tasks `BLOCKED(Qn)`.
6. **Hand the plan over. This step is required, the loop breaks without it.** Set `Status: Draft for review`, add an empty `## Changelog`, set
   `Waiting on: Reviewer`, stage the plan, write `Reviewer` to the plan's `.turn` file, then delete
   the spec's `.turn` file. Go to **Process** step 1 on the plan.

If you started directly on a plan doc, begin at the plan loop.

## Output

- **During the loops:** Changelog entries and doc edits, staged but never committed. In the next
  phase, also the new plan file and the spec's `PLAN:` entry.
- **Execute-plan mode only:** code, test and config changes, one commit per task on a
  non-worktree branch, a push, and one PR per repo (details in the reference).
- **A short chat message only when the skill ends:** plan ready, PR open, run blocked, questions
  waiting on the human, or the reviewer went quiet.

Outside execute-plan mode the Worker makes no commits, pushes or PRs. It only stages. The Reviewer
commits the staged docs after verifying them (see `tony:reviews-work`), so a doc you staged may be
committed by the time you next read the repo. Treat that as normal.
