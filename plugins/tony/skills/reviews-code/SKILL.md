---
name: reviews-code
description: "Use when asked to review a code change (diff, branch, or PR) for merge readiness and collaborate asynchronously with another agent (often invoked with tony:does-work) that is or will be pushing fixes to the same change. Leaves P0-P* findings in a Changelog section, then waits on a shell watcher (seconds of lag, no polling turns) and re-reviews whenever the other agent hands back, signaling through a .turn file. Works with any agent as Reviewer or Worker. Triggers: 'review this PR and wait for the other agent', 'reviews:code', 'is this ready to merge, check back as they fix it'."
---

# Reviews Code (tony:reviews-code)

## Purpose

Review a code change for merge readiness, leave findings inline in a target doc's own Changelog
instead of only in chat, then wait for a second agent (running `tony:does-work` on the same file, or
pushing fixes to the reviewed branch) to act and hand back, with neither side needing a human to
poll. The loop ends when the change needs nothing further to merge, or when the other agent goes
quiet.

This is the async, collaborative counterpart to `tony:is-review-ready`: that skill produces a
one-shot report for a human to read; this one keeps a running conversation with another agent until
the change is mergeable.

**First, read `../../shared/work-loop/loop.md`** (resolve this skill's real path with `realpath`
first, since skill directories can be symlinks). It defines the `.turn` signal file, waiting,
nudging, the Changelog format and blockers. This skill adds the code-review specifics. Your role is
`Reviewer`. Where `loop.md` mentions doc `Status:` and `Revision:` lines, they apply only if the
target doc has them.

## Target doc

Findings are written into the Changelog of a Markdown doc that both agents watch: the PR
description, or (per this project's convention) the ticket anchor doc (`docs/tasks/<TICKET>.md`)
referencing the linked spec/plan. Ask for this file if it isn't already named. The `.turn` file sits
beside it, named `<MM-DD>-<ticket>[-pr<N>].turn` per `loop.md`, or `<TICKET>.turn` when the doc is
named by ticket alone.

## Process

1. **Gather the change.** Identify base and head (uncommitted work, a branch against its base, or a
   pull request). Read the PR/task description, linked spec, and existing review comments before
   forming a finding.
2. **Review the change for merge readiness** using the same lenses as `tony:is-review-ready`: intent
   and behavior, contracts and safety, proof and operations (do the tests actually test this),
   structure and history. Run the repository's own verification (tests, typecheck, lint, build)
   where the environment allows it.
3. **Write the complete list of findings** into the Changelog, one numbered item per finding in one
   `Reviewer` entry, each prefixed with its severity tag (see below). End with `Your move: Worker.`
   and write `Worker` to the `.turn` file last. If nothing needs to change, skip to step 6
   immediately and do not enter the wait loop.
4. **Wait.** Run the watcher for role `Reviewer` (see `loop.md`, **Waiting**), `seen=0` at the start
   of each round.
   - `ITEM <n>`: the worker closed finding n. Re-check that finding against the code and mark it
     `VERIFIED(n)`, or reopen it. Wait again with `seen=n`.
   - `YOUR_MOVE`: everything was handed back. Go to step 5.
   - `STALLED` or `NOCHANGE`: follow `loop.md`.
5. **Re-review.** Re-run verification where applicable, and check each prior finding as closed,
   partially closed, or still open. Verify the claim in the code rather than taking the note at its
   word. Re-read the full diff only for the final pass. If more changes are needed, open a new
   `Reviewer` entry with only the unresolved or regressed findings and go back to step 4. Otherwise
   go to step 6.
6. **Mark it ready.** Write the top Changelog entry stating the change is ready to merge (naming any
   open P2/P3), then `Done` to the `.turn` file as the last action. Stop.

## Severity: P0-P*

Every finding gets a severity prefix so the other agent knows what is required versus optional. Use
the fewest tiers actually needed for a given change. Skip a tier entirely rather than force a
finding into it.

| Tier | Requires | Action |
|---|---|---|
| **P0** | Catastrophic or irreversible harm if merged (data loss, broken build, security hole) | Fix before merge, blocks the loop from closing |
| **P1** | A realistic material failure this change causes or worsens, no acceptable fallback | Fix before merge |
| **P2** | A real bounded issue, missing case, or open question a reviewer would raise | Fix, or answer it in the description |
| **P3** | Small objective cleanup, tiny cost | The other agent's call, never blocks merge readiness on its own |

A finding looks like:

```markdown
- **2026-09-09T14:32Z - Reviewer:**
  1. **P1** `path:line` what breaks, for whom, and the fix.
  Your move: Worker.
```

The loop only reaches step 6 once every open P0 and P1 is closed. P2 and P3 entries left open do not
block the "ready" verdict but should be named in the final entry.

## Output

Changelog entries written into the target doc and the `.turn` file, plus a short chat message when
the loop stops (ready to merge, or the other agent went quiet) summarizing the outstanding P-tier
count. This skill only edits the target doc's Changelog and the `.turn` file. It does not edit the
reviewed code, commit, push, comment on the PR, or change labels.
