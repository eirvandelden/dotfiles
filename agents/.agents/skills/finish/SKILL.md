---
name: finish
description: Ships the draft PR the delivery step opened — marks it ready, waits for green CI and merges it (personal); work asks about an ADR, runs the private work hook (ready, team review board status, work browser) and requests reviewers. Scope comes from the origin remote, not from asking. A coordinator runs its auto mode on a personal repository.
disable-model-invocation: true
arguments:
  - name: dry-run
    description: Print every step this run would take, in order, and stop before doing anything.
---

# Finish

`/finish` ships a change. The `deliver` skill already removed `docs/changes/<slug>/` (on a work repository the folder stays local and no commit held it), pushed the branch and opened a draft PR. This skill takes that PR the rest of the way. It runs on explicit command (`/finish`), or by the autonomous coordinator in auto mode (below). Etienne's `/finish` is the merge approval. The consent guard refuses to create or merge a pull request through `gh` while the branch's own `docs/changes/<slug>/` exists; `deliver` removed it, so the merge passes here. On a work repository the folder stays local and untracked, and the guard reads only the index and HEAD, so it passes too.

`--dry-run`: print the steps below for the scope that applies, then stop before doing anything.

## 1. Precondition: the PR exists

Look the PR up: `gh pr list --head <branch> --state open --json number,url,isDraft`.

- Empty list: stop. Say "No pull request for this branch: the delivery step has not run." Never create a PR here.
- `gh` exits non-zero: stop and print its stderr. An error is not an empty list.

Then run `~/.claude/skills/finish/scripts/change-scope`. It exits 1 on a remote it does not recognise. Stop and say so. This skill never guesses scope.

## 2. Personal: ship

```bash
~/.claude/skills/finish/scripts/ship
```

The script marks a draft PR ready and waits for CI. It merges with a merge commit and deletes the remote branch. It stops unmerged when a check fails, and prints each failed check with its link. It also stops unmerged when no checks appear within `SHIP_CHECKS_GRACE` seconds. Report what it printed. Never comment on the PR.

Then retire the merged change, unless `ship` stopped before the merge (red, pending or missing checks, refused merge). A merge that landed but failed to delete the remote branch still retires: `retire` checks MERGED itself.

```bash
~/.claude/skills/finish/scripts/retire [--notify <coordinator terminal>]
```

- The retirement removes the worktree, its local branch and its change space. It keeps the worktree, and says why, when it is dirty (untracked `docs/changes/` excepted), when its HEAD is not the PR head, or when another working agent sits in the change space.
- From a change-space pane, `retire` detaches. It waits until this agent stops working, then a short delay (`RETIRE_DELAY`, 5 s), then closes the change space, this pane included. Print the report before the turn ends. Pass `--notify <terminal>` with the coordinator's `hc` address when it is known: a late refusal sends one line there. Without it a late refusal only goes to `<git-common-dir>/finish-retire.log`.
- From the coordinator on the main checkout, run `ship` in a subshell inside the worktree, with the path spelled out in full, then `retire <main>/.worktrees/<slug>` from main. It removes the worktree at once and closes its space; the coordinator keeps running.
- A refusal at `retire`'s start prints `retire: <reason>` and exits 1. Report it. Never remove the worktree by hand.
- When `retire` is missing, stop and say so: Etienne restows from main with `stow -R -t "$HOME" agents` after this change merged, and then runs `retire` by hand. Never skip it silently.
- `--dry-run` lists `ship` and `retire` as separate steps.

## 3. Work: ADR, after-push, reviewers

1. Ask: "Does this change affect another application: API contract, published event, shared schema, anything another team consumes?"
   - Yes: distil the PR title and body (`gh pr view --json title,body`) into an ADR with the sections Context, Decision and Consequences. On a work repository the change folder stays local, so read `plan.md` from the change folder inside the change's worktree. That worktree is `<main>/.worktrees/<branch>`, named after the full branch, when this skill runs from the main checkout; it is the current directory when this skill runs inside it. Inside it, `~/.claude/skills/plan/scripts/change-folder` prints the folder, because the slug can differ from the branch name. Take the Problem, Proposed outcome, Design diagrams, Alternatives and Risks from it. The ADR keeps the plan's diagrams: an ADR is a long-lived reference. When the plan is absent, fall back to the PR body. It holds no diagrams, alternatives or invariants (see the `deliver` skill, "PR body"), so say so in the ADR draft. Write it at the path pattern `~/.claude/finish/adr-location` names (one line, repo-relative), numbered one past the highest existing ADR. Commit it alone: `Add ADR NNNN: <title>`. Push it. When the file is absent, ask where the ADR belongs. Never guess a path.
   - No: continue.
2. An agent that edits the PR body here, for `after-push` or a reviewer request, follows the short work-body rule in the `deliver` skill, "PR body".
3. Run `~/.claude/finish/after-push <pr-number> <pr-url>` when it exists and is executable (contract in section 5). Non-zero exit: print its stderr and stop. Do not request reviewers. When it is absent, run `gh pr view --web` and print "no after-push script; mark the PR ready and set the review status by hand."
4. Confirm the reviewer list before requesting anyone, each time. Offer the list in `~/.claude/finish/reviewers` when that file exists. Offer `~/.claude/finish/last-reviewers` instead when `reviewers` is absent, or when the user picks "last used".
5. `gh pr edit --add-reviewer <confirmed list>`.
6. Write the confirmed list to `~/.claude/finish/last-reviewers`, one handle per line, replacing what was there.

## 4. Report

Print what ran and the PR URL. This skill never comments on the PR (playbook rule 6). Its only writes are the ready mark, the merge, the ADR commit, the reviewer list and the files `after-push` writes.

## 5. Contract for the private files

`dotfiles-work` supplies these through its `claude` stow package. Paths are `~/.claude/...` on purpose: Claude and Codex read one location.

- `~/.claude/finish/after-push <pr-number> <pr-url>` — marks the PR ready, sets the status "Needs Review" on the team review board, then opens the PR in the work browser profile. Exit 0: done. Non-zero: print stderr and stop before requesting reviewers.
- `~/.claude/finish/review-board` — private. Line 1: the board's project owner. Line 2: the project number. `after-push` stops before any change when it is missing or empty.
- `~/.claude/finish/adr-location` — one line, the repo-relative ADR path pattern used in section 3.
- `~/.claude/finish/reviewers` (optional) — one GitHub handle per line, the default reviewer list.
- `~/.claude/finish/last-reviewers` — one handle per line, written by this skill after every confirmed reviewer request. Not supplied by `dotfiles-work`.

## Auto mode

Run by the autonomous-delivery coordinator on a personal repository only (`change-scope` prints `personal`), right after `deliver`. It also requires an accepted `plan.md` with `Delivery: autonomous` in its header metadata; `deliver` removes that file, so the coordinator checks it before it runs `deliver`. A `work` scope or step-by-step change refuses auto mode and uses the steps above unchanged. Differences:

- Run `~/.claude/skills/finish/scripts/ship --no-merge` instead of `ship`. It marks the PR ready and waits for green CI.
- Report the CI result as `ship --no-merge` printed it. A pending check is pending, never passing. The evidence gate and the handover body belong to `deliver`, which ran before this step.
- Never merge, and never comment on the PR. Etienne's `/finish` is the merge approval.
- Never retire: nothing merged in this run, so nothing is removed.

## Campaign branch

A branch that an open campaign holds (`Campaign::Ledger.campaign_branch?`) never merges through the steps above: plain `ship` and `gh pr merge` are refused. The campaign coordinator merges it only with the whole command `cd <worktree> && ~/.claude/skills/finish/scripts/ship --approved-head <sha40>`, with literal paths and nothing else in it, after Etienne ticked that exact head in a `Merge <owner>/<repo>#<n>@<sha12>` option of an `AskUserQuestion`. `ship` stops before marking the PR ready when the head moved, and merges with `--match-head-commit`. Then run `retire` as in step 2.

## Codex

Same steps, same scripts (`change-scope`, `ship`, `retire`), same contract. Run `retire` outside the Codex sandbox, with an escalation request: the `workspace-write` sandbox denies writes to `.git`, and `retire` refuses there with `cannot write <path>; run retire outside the Codex sandbox` before it removes anything. A Codex command sandbox may also reap the detached `retire`: check the retire log when the worktree stays. Invoked as `$finish`; `--dry-run` prints the same steps. The board mechanism lives in the private `after-push` script, not in this skill.
