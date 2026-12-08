# Execute-plan mode: plan ready, implement, commit per task, push, PR

Runs **only** when the user's request said "execute plan" **and** the plan meets all three "plan
ready to execute" conditions in the skill. The user's "execute plan" is the explicit authorization
for this run's branch, commits, push and PR. It does not carry over to any other run.

1. **Announce it** in the plan's Changelog with a `Worker` entry: `EXECUTING: starting
   implementation of this plan.`
2. **Get on the right branch, inline, never in a worktree.** In each repo the plan touches:
   - **On the default branch** (`main`/`master`): `git fetch`, then create and switch to a new
     branch from the up-to-date default branch, named per the repo's convention.
   - **On another branch:** check that it is new for this work: no commits beyond the default
     branch that do not belong to this feature, and no open PR for something else
     (`git log <default>..HEAD`, `gh pr list --head <branch>`). If it is new, use it. If it carries
     unrelated work, stop and ask rather than mixing the two.
   - Never create a worktree for this.
3. **Implement task by task, inline.** Use `superpowers:executing-plans` if available, inline in
   this session with no subagents or worktrees, unless the user said to use subagents. Follow each
   task's steps: failing test, watch it fail, implement, watch it pass, then the task's
   verification. Tick each step's checkbox as you finish it.
4. **Stage, then commit, per task.** When a task is done and verified:
   1. Check `git status` and `git diff --cached` first. The loop's own spec and plan docs may
      be staged (and in another repo, the planning repo, they are not part of this branch at all).
      If anything else is staged that is not this task's work (another session may share the
      branch), stop and ask.
   2. Stage exactly the files this task changed (`git add <paths>`), never `git add -A` or `.`.
      Never stage `.turn` files.
   3. If anything is staged, commit it with a message naming the task (for example
      `Task 3: send all-or-none progress identity`), ending with the attribution trailer the
      environment specifies.
   4. Move on to the next task. One commit per task, in plan order. A task spanning two repos gets
      one commit in each.
   The plan and spec docs are committed with the task that last changed them (checkbox ticks
   included). Docs the skill did not write are never staged.
5. **Do not stop between tasks.** A finished task is a reason to start the next one.
6. **A blocker stops only the tasks that depend on it.** Real blockers:
   - a test or build that fails for a reason the plan did not anticipate, after a genuine attempt
     to fix it
   - a step that needs a decision or permission only the user can give (a production database
     write, a deploy, a precondition the plan asks you to confirm)
   - a contradiction between the plan and the code that changes the design
   - unrelated staged files or an unrelated branch (steps 2 and 4.1). These stop everything.

   For the first three: add `Q<n>` under `## Open questions` in the plan, mark the task
   `BLOCKED(Q<n>)`, skip it and every task that depends on it, and **continue with the independent
   tasks**. Leave finished tasks committed. When nothing unblocked is left, add a `BLOCKED:`
   `Worker` entry listing the skipped tasks and what each needs, send the user one message with all
   questions, set `Waiting on: Human`, and end the skill. Do not push or open a PR for a run that
   still has blocked tasks.
7. **Finish: push, open a draft PR, then verify.** When every task is committed:
   1. `git push -u origin <branch>` in each product repo touched. Docs in the planning repo are not
      pushed by this skill.
   2. Open a **draft** PR per repo with `gh pr create --draft` before running any slow suite, so the
      user can review in parallel. Follow the user's PR rules: the title starts with the ticket in
      square brackets and a colon (`[SOUR-1904]: ...`), and labels follow the repo's convention
      (`gh label list`, never create labels). The body covers: what and why (summarize the spec's
      goal and the plan's tasks inline, and **do not link or path-reference planning-repo docs**,
      teammates cannot open them), a per-task summary matching the commits, how it will be
      verified, deviations from the plan, anything the user must still do (deploys, migrations,
      production scripts, manual checks), and links to the sibling PR when two repos are involved.
      Link tickets and PRs as `[ID: title](url)`. End it with the attribution line the environment
      specifies.
   3. Run the plan's final verification. Add a `DONE:` `Worker` entry with the results, set the
      plan's `Status:` to `Implemented`, commit that doc change, and update the PR description with
      the verification results.
   4. Report the PR URLs. That ends the skill.

Never force-push, rebase shared history, or merge the PR.
