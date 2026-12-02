# Delivery account: finish-removes-worktree-and-space

## Behaviour delivered

On a personal repository, after `/finish` merges the PR, the new finish step `retire` removes the merged change's worktree, its local branch and its herdr-app change space. Etienne no longer removes the worktree with the mouse.

- From a change-space pane, `retire` checks first, prints `retire: <name> goes in <n> s`, detaches, waits for the calling agent to stop (`hc wait`, only when an agent runs in the caller terminal), waits `RETIRE_DELAY` (5 s), then closes the change space, its own terminal included, and removes the worktree and branch.
- From the coordinator on the main checkout, `retire <main>/.worktrees/<slug>` runs at once and prints the result.
- The worktree stays, with the reason printed, when it is dirty, when its HEAD is not the PR head, when another agent in the space is working, or when the git admin directory is read-only (Codex's `workspace-write` sandbox). Late refusals go to `<git-common-dir>/finish-retire.log` and, with `--notify <terminal>`, one `hc send` line.
- The pull-hook sweep and `worktree-create` now keep a merged worktree whose HEAD differs from the PR head, instead of deleting its unpushed commits with `branch -D`.
- `herdr-app-pane close-at --including-own` and `worktree-pane close --including-own` let the caller's own space close; a busy agent in another terminal of the space refuses the close.

## Evidence

- Live, herdr-app (`live-detached-retire`, pass at e132b20f): a change space for a scratch clone's merged `.worktrees/foo` ran `retire` from its own login shell. It printed `retire: foo goes in 3 s`, exited 0, the log showed `started` then `removed` 6 s later, the terminal ended `killed`, the space left `herdr-app ls`, and worktree and branch were gone. A dirty `.worktrees/bar` refused synchronously and its space stayed.
- Live, Codex (`codex-detached-retire`, pass at e132b20f): `retire` inside `codex exec` with the default `workspace-write` sandbox refused with `cannot write <repo>/.git/worktrees/baz; run retire outside the Codex sandbox`, exit 1; the worktree stayed intact. The first run at 0b68acc8 found that `git worktree remove` half-deleted the worktree there; the write probe fixed it.

## Check results

- `bin/test`: 128 files, 0 failed (at 148e6669, code at e132b20f).
- `rubocop` on the 15 touched Ruby files and scripts: no offences (e132b20f).
- lefthook pre-commit hooks, `no-hardwrap` included, passed on every commit. The repository has no Brakeman or Bundler Audit.

## Review outcome

Four Claude reviewer rounds. Round 1: 5 nits, round 2: 3 nits, round 3: 1 nit, all fixed. Round 4 at e132b20f: no findings. No Codex review (`Codex review: no`).

## Limitations

- `retire` is a new file in the `agents` package. Etienne restows from main after the merge (`stow -R -t "$HOME" agents`); until then `/finish` says `retire` is missing, so this change's own `/finish` cannot retire itself. `lib/removal.rb` loads through the real path and needs no restow.
- Codex runs `retire` outside its sandbox, with an escalation request.
- The busy-agent check is best effort: an agent that starts working between the check and `space.close` can still be closed.
- Outside herdr-app the caller's working folder disappears under a running agent.
- `WorktreeTools::Sweep` is 163 lines, above the ~100-line target.
- Not exercised live: the agent `hc wait` path, a busy-agent refusal, `--notify`, and a successful removal from Codex outside its sandbox. Tests cover them with stubs.
