---
name: cpr
description: "Use when the user says 'cpr', 'commit push and ready', or asks to commit, push, and open a pull request that is ready for review with a complete description. Running this skill is the explicit ask to commit, push, and open the PR for the current changes."
---

# CPR (tony:cpr)

Commit, push, and open a PR that is ready to review.

## Process

1. **Inspect:** run `git status`, `git diff HEAD`, `git branch --show-current`, and `git log -5 --oneline`. Stop if there is nothing to commit and no unpushed commits.
2. **Ticket:** find the ticket key from the branch name, the user's message, or recent commits. If none, ask once. Look the ticket up (Linear `get_issue`) for its title and URL.
3. **Branch:** on the default branch, create `rogerprz/<PROJ>-<####>-<3-5-word-slug>` from it. Add `pr-N` only when the PR count of a multi-PR ticket is known. After branching from `origin/<base>`, run `git branch --unset-upstream`.
4. **Commit:** stage the intended files by path (never secrets, `.env`, or `.turn` files). Use a conventional message that explains why. End it with the attribution line from the session's system reminder. Do not skip hooks.
5. **Push:** `git push -u origin <branch>`. Never force-push. Never push to the default branch unless the user says so.
6. **Create the PR** (skip if one exists, and update its description instead):
   - **Title:** `[TICKET]: type(scope): summary`, using the ticket's own project key.
   - **Labels:** in `studio`, `studio2`, `studio3`, `studio4` add exactly `code-review` and `claude-review`. Elsewhere run `gh label list` and use only labels that exist. Never create labels.
   - **Description:** complete and ready to review, in this order:
     1. What changed and why.
     2. Ticket link as `[ID: title](url)`.
     3. Notable decisions and risks.
     4. Tests run, with real results.
     5. Manual test steps, or "not applicable".
     6. End with the PR attribution line from the session's system reminder.
   - Open it ready for review (not draft) when the work is complete. Open it as draft only if the user asks or checks are unfinished, and say so.
   - Never link planning-repo paths or docs. Link Linear, GitHub, or Confluence, or summarize inline.
7. **Verify:** run `gh pr view --json url,isDraft,labels,title` and confirm the title prefix, labels, and ready state.

## Output

Report the PR URL as a `[#N: title](url)` link, the labels applied, and anything skipped or failed. Do not merge. No em dashes in any PR text.
