# Work loop protocol (shared by tony:does-work and tony:reviews-work)

Read this once at the start. It holds everything the work-loop skills have in common. Scripts are in
this directory: `wait-turn.sh`, `wait-plan.sh` and `heartbeat.sh`. From a skill directory the path is
`../../shared/work-loop/`. Skill directories can be symlinks (`scripts/install-skills.sh` links them
into `~/.claude/skills/` and `~/.agents/skills/`), so resolve the skill's real path first
(`realpath <skill dir>`), then append `../../shared/work-loop/`. Use the absolute result everywhere.

## Roles and paths

- Two roles: `Worker` and `Reviewer`. Any agent (Claude, ChatGPT, other) can take either role, and
  both skills work both ways. Write role names only, never agent or model names.
- When the user gives a doc path, it is authoritative. Resolve it to an absolute path and derive the
  repo from the doc's parent directories, not from the current workspace. Report the resolved path in
  the first update if it differs from the working directory.

## Doc header

Three lines at the top, under the title. Edit each in place, never add a second.

```markdown
Status: Draft for review
Revision: v2
Waiting on: Reviewer
```

- `Waiting on:` is `Worker`, `Reviewer`, `Human` or `None`. Set it with every hand-off.
- `Revision:` starts at `v1` and goes up by one at each Worker hand-back (`v2`, `v3`). Tag the Worker
  entry with it. When the doc is ready, the number freezes. A new scope request on a ready doc reopens
  it as `vN.1`, then `vN.2`.

## Signal file (the `.turn` file)

One file per doc, in the doc's own directory, named after the doc's date-and-ticket prefix:
`<MM-DD>-<ticket>[-pr<N>].turn`. Copy the prefix from the doc name. `pr<N>` appears only when the
doc name has it, so a single-PR ticket is `12-07-sour-10648.turn`. A spec and its plan are in
different directories, so each has its own file.

- **Line 1 is the state:** `Worker`, `Reviewer`, `Human`, `Done`, or `Both:<n>`.
- **Its modified time is the heartbeat.**
- Do not gitignore it and do not stage it. It shows as untracked in `git status`, which is how the
  user sees the loop state. The Worker deletes it after it consumes `Done` (see **Ready**).
- **Write order, always:** edit the doc, write the Changelog entry, set `Waiting on:`, stage (Worker
  only, see the skill), and write the `.turn` file last. The other side never sees a half-written doc.
- **While it is your turn,** the heartbeat must run. `wait-turn.sh` starts it for you when it prints
  `YOUR_MOVE`. Start it yourself in the other cases (after `ANSWERED`, and for a new file you
  create): `nohup <dir>/heartbeat.sh <turn-file> <role> >/dev/null 2>&1 &`. It exits when the turn
  passes. If your harness cannot keep a background process, `touch` the file at every tool call and
  before any long step.
- Claude only, optional: after writing the file, `ListAgents` then `SendMessage` to ping the other
  session ("doc updated, your move"). Never depend on it. ChatGPT cannot receive it.

## Waiting

Run `<dir>/wait-turn.sh <turn-file> <role> [max-seconds] [seen] [doc]`. It costs no model tokens and
checks every 2 seconds.

- **Claude:** run it in the background (`run_in_background`) and do nothing until it exits. Do not
  poll it. Use the default max (900).
- **Other agents:** run it in the foreground with max 60 to 90 seconds, and run it again on `NOCHANGE`.
- **Fallback with no shell:** use your harness's sleep tool at 30 second intervals and read line 1 of
  the turn file.

| Output | Meaning and action |
| --- | --- |
| `YOUR_MOVE` | Read the other role's newest Changelog entry and act. |
| `ITEM <n>` | Reviewer only. The Worker finished item n. Verify it (see the Reviewer skill). |
| `DONE` | The doc is ready. See **Ready**. |
| `ANSWERED` | No empty `ANSWER:` line is left in the doc. Resume the blocked items. |
| `STALLED` | The other side's heartbeat is older than 10 minutes (`WAIT_STALL`, seconds). See **Nudge**. |
| `NOCHANGE` | Nothing yet and the other side is alive. Run it again, however many times it takes. Stop only by the **Quiet limit** below. |

**Quiet limit (by the clock, never by a count of runs).** When you start waiting after a hand-off,
run `date +%s` and keep that number as `quiet-start`. Each time the watcher returns, run `date +%s`
again. **Reset `quiet-start` to now** whenever line 1 of the `.turn` file changes or the doc's
modified time changes. A heartbeat alone does not reset it, because a heartbeat script can outlive
a dead agent. While the other side is alive (no `STALLED`), keep waiting until the limit. Stop and
report only when 2 hours have passed with no reset (8 hours while waiting on a human), and say
"alive but no progress" if the heartbeat was still fresh. Counting `NOCHANGE` results is wrong,
because a 60 second foreground run would hit any count in minutes.

You sleep, you wake, you resume the skill yourself. Never end a turn by saying the wait is
"someone else's loop". Stop only for a stop condition in your skill, and say so.

## Nudge

On `STALLED`:

1. Write one `NUDGE` Changelog entry saying whose move it is and how long it has been quiet. Do not
   add more than one per stall.
2. `touch` the `.turn` file. This restarts the stall clock and is the other side's grace period. If
   you skip it the watcher prints `STALLED` again at once and the nudge gets no time to work.
3. Claude only: also try the optional ping.
4. Remember the nudge as `nudged` until it clears. **It clears** when the watcher returns anything
   other than `NOCHANGE` or `STALLED`, or when line 1 of the `.turn` file changes. `NOCHANGE`
   results keep it set. Run the watcher again.
5. If it prints `STALLED` while `nudged` is set, that is another 10 quiet minutes after the touch:
   stop and tell the user which phase you were in and what state each doc is in.

## Renamed docs and handoffs

When a doc or turn file is renamed during a live loop, the Worker records the new absolute doc and turn paths in the latest Changelog handoff and signals the new turn file last. Tell the other participant the new paths when a communication channel is available. Never use a symlink as a heartbeat substitute: its timestamp can differ from the target.

On `NOCHANGE` or `STALLED`, check the latest handoff in the current doc or its successor before waiting again, and use the newest `PLAN:` / `TURN:` paths. If a watched file or doc has disappeared, locate the renamed successor in the same repository (including a moved spec); do not keep waiting on the missing path. A user-provided corrected path is authoritative. Resume the watcher on the new turn file without resetting progress or treating a rename as a stall.

## When the signal and the doc disagree

The doc header is the record and the `.turn` file is only the wake-up. On `STALLED` or on the first
`NOCHANGE` after a hand-off, read the doc header before nudging. If it says `Waiting on:` your role
and the doc is complete (not `Plan creation in progress`), treat it as `YOUR_MOVE`: write your role
to the `.turn` file and continue. Do not wait for a signal the other side forgot to write.

## Changelog format

At the bottom under `## Changelog`, newest entry on top. Role is `Reviewer` or `Worker`.
Timestamp is ISO 8601 UTC.

```markdown
## Changelog

- **2026-12-08T18:41Z - Reviewer (v2):**
  1. **Blocker:** the change needed.
  2. **Nit (non-blocking):** the change needed.
  Your move: Worker.
```

- Numbered sub-list when there is more than one item. Never flat prose.
- Every entry ends with `Your move: <role>.` (or `Human`).
- **No acknowledgement entries.** The heartbeat shows you are active.
- **One entry per round, edited in place** while the round is open. A Worker marks `DONE(n)` and a
  Reviewer marks `VERIFIED(n)` inside their own entry as each item closes. Do not add a new entry
  per item.
- Read only entries newer than the last one you saw, not the whole log.

## Per-item hand-off (when a round has 2 or more items)

1. The Worker finishes items one at a time. After each, it marks `DONE(n)` in its entry and writes
   `Both:<n>` to the `.turn` file (n is the number of items handed back so far **in this round**,
   so it restarts at 1 each round).
2. The Reviewer wakes on `ITEM n`, checks only those items, marks `VERIFIED(n)` or a new blocker, and
   waits again, passing `seen=n`. At the start of every new round it passes `seen=0`.
3. When the Worker has handed back or blocked every item, it writes `Reviewer`.
4. The Reviewer verifies the rest. When every item is verified or blocked, it writes the ready marker.

## Blockers

A blocker stops only the items that depend on it.

1. Add `## Open questions` to the doc if it is missing. Add `- **Q1:** the question. Blocks: <items>.`
   with an empty `ANSWER:` line under it. Mark the item `BLOCKED(Q1)`.
2. Keep working every independent item, including later plan tasks. Do not stop.
3. Stop only when nothing unblocked is left. Send the user one message with all open questions,
   set `Waiting on: Human`, write `Human` to the `.turn` file, and run the watcher with the doc path
   (5th argument). It prints `ANSWERED` when a non-empty `ANSWER:` appears.
4. On `ANSWERED`, write `Worker` to the `.turn` file, restart the heartbeat (it stopped while the
   state was `Human`), resume the blocked items, and continue.
5. A Reviewer who cannot judge an item marks it `NEEDS-HUMAN`, finishes the rest, and may write
   `READY (open: Q1)`. Unanswered questions carry forward into the next doc as open questions, and any
   plan tasks that depend on them are `BLOCKED(Qn)`.

## Review discipline (keeps rounds short)

1. The first Reviewer pass gives the complete list, every item tagged `Blocker` or `Nit`.
2. Later passes only check that earlier items are closed and that nothing regressed. No new
   preferences.
3. After `v3`, only blockers can hold the doc. Nits become a non-blocking list in the READY entry.

## Ready

- **Reviewer writes, in this order:** the top Changelog entry containing `READY`, the doc's
  `Status:` line (`Ready for planning` for a spec, `Ready for implementation` for a plan), then
  `Done` to the `.turn` file as the last action.
- `READY` and `Status:` are the permanent record. `Done` is only the wake-up signal.
- **Worker reads `Done`,** moves to the next phase, then deletes that `.turn` file. A leftover
  `.turn` with `Done` means it has not been picked up yet. When the plan is ready to execute, the
  Worker deletes every `.turn` file for the ticket (spec and plan). No loop files stay behind.
- A spec's `READY` does not count for its plan. The plan needs its own.
