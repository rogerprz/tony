---
name: reviews-work
description: "Use when asked to review a spec or plan doc and collaborate asynchronously with another agent (often invoked with tony:does-work) that is or will be editing the same doc. Leaves a complete, severity-tagged change list in the doc's Changelog, then waits on a shell watcher (seconds of lag, no polling turns), verifies items as the worker finishes them, and signals through a .turn file. Works with any agent as Reviewer or Worker. Triggers: 'review this spec and wait for the other agent', 'reviews:work', 'collaborate on this plan doc'."
---

# Reviews Work (tony:reviews-work)

Review a spec or plan doc and leave change requests in the doc's own Changelog, not only in chat.
A second agent running `tony:does-work` on the same file picks them up, acts, and hands back. Neither
side polls the other or needs a human. The loop ends when the doc needs nothing further or the
other side goes quiet.

**First, read `../../shared/work-loop/loop.md`** (resolve this skill's real path with `realpath`
first, since skill directories can be symlinks). It defines the doc
header, the `.turn` file, waiting, nudging, the Changelog format, per-item hand-off, blockers,
review discipline and the ready marker. This skill only adds the Reviewer's part. Your role is
`Reviewer`.

## Stop conditions

1. **The doc needs nothing further,** on the first read or after verifying the worker's changes.
   Write the ready marker in the order given in `loop.md` (**Ready**), ending with `Done` in the
   `.turn` file. If the doc is a spec, continue to **Next phase** before ending your turn.
2. **The worker went quiet:** `STALLED` again after one nudge and its grace period, or the **Quiet limit** in `loop.md` passes (2 hours by the clock, 8 hours while waiting on a human).
   Stop and tell the user.

A plan's `READY` is the end of this skill's work. There is no phase after it.

## Process

1. **Read the whole doc once.** Judge it on its merits: does it satisfy its goal, and is anything
   ambiguous, missing, or inconsistent with decisions already in the doc. Later, to see what the
   worker changed, run `git -C <repo> diff HEAD -- <doc>`. That covers staged and unstaged edits
   together, and it is exact because you commit each verified pass (see **Committing the reviewed
   docs**), which moves `HEAD` forward. A brand-new plan the worker staged shows as all added.
2. **Write the complete list.** One new `Reviewer` entry, a numbered list, every item tagged
   `Blocker` or `Nit (non-blocking)`. Set `Waiting on: Worker`, end with `Your move: Worker.`, then
   write `Worker` to the `.turn` file last. If nothing needs changing, go straight to stop
   condition 1 and do not enter the loop.
3. **Wait.** Run the watcher for role `Reviewer`, passing `seen=0`. Pass `seen=0` again at the start
   of every new round, because the worker's item count restarts at 1.
4. **On each result:**
   - `ITEM <n>`: the worker finished item n. Check only the items marked `DONE` that you have not
     verified. Read the sections they name and the `git diff HEAD` output, not the whole doc. Mark each
     `VERIFIED(n)` in your own entry, or raise a new blocker there. Then wait with `seen=n`.
   - `YOUR_MOVE`: the worker handed back everything. Verify the rest the same way. Then:
     - Every item verified or blocked and no new blocker: write the ready marker (a full read of the
       doc first, one time only). If open questions remain, write `READY (open: Q1, ...)`.
     - Something is still wrong: open a new `Reviewer` entry (next round) with only the unresolved
       or regressed items, set `Waiting on: Worker`, and write `Worker` last. Follow the review
       discipline in `loop.md`.
   - `ANSWERED` or `DONE`: not expected for the Reviewer unless you are waiting on a human. Read
     the doc and continue.
   - `STALLED` or `NOCHANGE`: follow `loop.md`.

## Committing the reviewed docs

The worker stages and never commits. The reviewer commits what it has verified. Running this skill
is the user's authorization for these doc commits only. It never pushes.

1. **When:** after every pass in which you finished verifying the worker's items (all items
   `VERIFIED` or `BLOCKED`), and again with the ready marker. Not after a pass with unverified
   items.
2. **What:** only the docs you reviewed that have staged changes: the target doc, and the spec if
   you are reviewing its plan and it has a staged `PLAN:` entry. Never the `.turn` file, never any
   other file.
3. **How:** `git -C <repo> commit -m "<message>" -- <doc path> [<spec path>]`. The paths make the
   commit cover only those files, so other staged files stay staged. Never `-a`, never `--amend`,
   never push. If the doc has unstaged edits the worker did not stage, stop and ask instead of
   committing them.
4. **Message:** `docs: review <key> <v<N>>, <verified | ready>`, then the attribution trailer the
   environment specifies.
5. **If the commit fails** (hook, identity, nothing staged), do not retry in a loop. Record it in
   your Changelog entry, leave the doc as is, and carry on with the loop.

## Next phase: spec ready, review the plan

Applies only when the reviewed doc is a spec. The plan is written by the worker, not by you.

1. **Find the plan.** Run `<dir>/wait-plan.sh <spec doc>`. It waits until the spec's Changelog has
   `PLAN: <plan path> TURN: <turn path>` and that turn file exists, then prints the turn path. Do
   not guess the path: the plan's date and `pr<N>` tag can differ from the spec's. Claude runs it in
   the background. Other agents run it in the foreground with max 60 to 90 seconds and repeat on
   `NOCHANGE`.
2. **Wait for the plan.** Run the watcher for role `Reviewer` on the printed path. `YOUR_MOVE` means
   the plan is ready for review. If the plan's header already says `Status: Draft for review` and
   `Waiting on: Reviewer` while the turn file still says `Worker`, the worker forgot the signal:
   follow **When the signal and the doc disagree** in `loop.md`.
3. If no plan appears within 2 hours in total (counted by elapsed time, whatever the per-run
   max), stop and tell the user no plan appeared. Include the `PLAN:` path if one was logged and the
   plan is still in progress.
4. **Review the plan as a new target doc** from **Process** step 1, with fresh state and its own
   `.turn` file. Do not write the plan yourself.

## Output

Changelog entries and header lines written into the spec or plan, plus the final ready marker and a
short chat message when the loop ends (ready, the worker went quiet, or no plan appeared). This
skill edits only the target doc's Changelog, `Status:`, `Waiting on:` and `Revision:` lines, and the
`.turn` file, and commits the reviewed docs as described above. It touches no code or other file and
never pushes.
