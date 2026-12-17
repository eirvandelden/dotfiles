# Review: lazygit-worktree-vs-main

## Round 1 — 2026-12-17T13:27:24Z — 1993176d (codex)

- [ ] Important: `WorktreeRecord.forget` lets `File.delete` raise when the record folder is not writable or a concurrent removal already deleted the record; that happens after the worktree is gone and aborts retirement or the sweep before the branch is deleted. Treat a deletion error as non-fatal so the remaining removal steps run. — `git/.config/git/worktree-tools/lib/worktree_record.rb:33` → fixed (A worktree record that cannot be deleted no longer stops the removal)
- [ ] Important: `Follow#folder` rescues only `Refusal`; a record that disappears during the read (retirement) or cannot be read makes `recorded_at` or `worktree` raise `SystemCallError`, so `; g` or `; f` exits instead of starting the command in the pane's folder. Treat record I/O failures as an unavailable record. — `herdr-app/.local/share/herdr-app-pane/follow.rb:48` → fixed (Follow runs in the pane folder when a worktree record cannot be read)

## Round 2 — 2026-12-17T13:31:47Z — 1993176d (claude)

No REVIEW.md or REVIEW.local.md at the repository root: the default passes ran (Bugs, Security, Compliance, Design). `bin/test` is green (121 files, 0 failed) and rubocop reports no offences on the changed Ruby files. HEAD is the SHA of round 1, so both round 1 findings stay open; this round confirms them and does not repeat them. Round 1's first finding also reaches `worktree-create`: `prepare_worktree` runs `Sweep`, so a failed `File.delete` in `WorktreeRecord.forget` aborts the create inside the lock.

Compliance: every acceptance criterion has its test from `## Proof`, all named tests exist, and no existing test was weakened, skipped or deleted. Security: no finding; record names are checked against `SAFE_NAME`, and commands run as argument lists.

- [ ] Nit: The class comment calls the record "the newest agent record". The glossary lists "agent record" under Avoid for **Worktree record**, because **Agent record** names the XDG session record. — `herdr-app/.local/share/herdr-app-pane/follow.rb:5` → fixed (Follow's comment calls the record a worktree record)
- [ ] Nit: `Follow` repeats the rule that maps a core and a terminal to a record: the `HC_SESSION`-or-`default` choice and the `SAFE_NAME` check also live in `WorktreeRecord.own`. `Follow` checks only the terminal name, not the core. Let `WorktreeRecord` own that rule, for example with a constructor that takes an env and a terminal. — `herdr-app/.local/share/herdr-app-pane/follow.rb:12` → fixed (WorktreeRecord.of maps a core and a terminal to a record for own and Follow)
- [ ] Nit: `WorktreeRecord.real` is a public class method that the plan's `### Signatures` does not sign. Sign it in the plan, or make it private to the record and give `Removal` another way to read the real path. — `git/.config/git/worktree-tools/lib/worktree_record.rb:38` → fixed (docs: plan for lazygit-worktree-vs-main signs WorktreeRecord.of and .real)

## Round 3 — 2026-12-17T13:48:06Z — 67021f19 (codex)

- [ ] Important: `Follow` accepts a record when `Window#started_at` answers nil (`hc get` refused or gave no `created_ms`), so a reused terminal address can open an earlier agent's worktree instead of the pane's folder. Require a known start time before a record counts as fresh. — `herdr-app/.local/share/herdr-app-pane/follow.rb:48` → fixed (Follow ignores a record whose terminal has no known start time)

## Round 4 — 2026-12-17T13:57:40Z — a9690af6 (codex)

No findings.

## Round 5 — 2026-12-17T14:02:26Z — a9690af6 (claude)

No REVIEW.md or REVIEW.local.md at the repository root: the default passes ran (Bugs, Security, Compliance, Design). `bin/test` is green (121 files, 0 failed) and rubocop reports no offences on the 14 changed Ruby files. Every round 1–3 finding holds at HEAD.

Bugs: no finding. Security: no finding; a record names a path only inside the git common dir, and both name parts pass `SAFE_NAME`. Compliance: every acceptance criterion maps to a named test in `## Proof`; no test was weakened, skipped or deleted. The untracked `herdr-app/.config/herdr-app/mods/` folder is not part of this change; leave it out of every commit.

- [ ] Nit: The launcher's header says it runs the command "in the worktree the agent beside it last made". Since the 2026-12-17 amendment it runs it in the worktree of the newest fresh record among the agents of the own tab, which can belong to another agent. Reword the comment to the tab rule. — `herdr-app/.local/bin/herdr-app-follow:2` → fixed (herdr-app-follow's header states the tab rule)
- [ ] Nit: `Window#tab_of` runs `hc get <own> --json` and then `listed_space` runs the same `hc get` again, so every `; g` and `; f` starts one extra process before the tool draws. Read the `herdr.space` and `herdr.tab` labels from one answer. — `herdr-app/.local/share/herdr-app-pane/panes.rb:120` → fixed (Window#tab_of reads the space and tab labels from one hc get)

## Round 6 — 2026-12-17T14:09:03Z — 44e28971 (codex)

- [ ] Important: `herdr-app-follow` resolves the git common dir from the launcher's own folder, so a split beside a shell in another repository, or outside git, never finds the record of an agent in the same tab. Resolve the common dir from each agent terminal instead. — `herdr-app/.local/bin/herdr-app-follow:10` → dismissed: by design in the accepted plan. A worktree record lives in the git common dir of its repository (Constraints, Domain terms), the launcher reads the common dir of its own folder (Signatures), and outside git it runs in the pane folder (Proof: test_outside_git_runs_in_the_pane_folder). Following agents across repositories would add an hc get and a git rev-parse per agent terminal to every key press and is outside this change's scope.

## Round 7 — 2026-12-17T14:15:08Z — 44e28971 (claude)

No REVIEW.md or REVIEW.local.md at the repository root: the default passes ran (Bugs, Security, Compliance, Design). `bin/test` is green (121 files, 0 failed), rubocop reports no offences on the 14 changed Ruby files, and `keys.json` parses. HEAD is the SHA of round 6; its one finding stays dismissed by design.

Security: no finding. Compliance: every acceptance criterion maps to a named test in `## Proof`; no test was weakened, skipped or deleted.

- [ ] Important: `Follow#newest` calls `recorded_at` a second time inside `max_by`. With two or more fresh records in the tab, a retirement that deletes one record after `record_for` read it (the window spans one `hc get` per later agent terminal) makes `recorded_at` answer nil, and `max_by` raises `ArgumentError: comparison of NilClass with Time failed`. `folder` rescues only `Refusal` and `SystemCallError`, so `herdr-app-follow` exits and lazygit or yazi never starts, against the invariant "`; g` and `; f` always start their command". Compare the mtime that `record_for` already read, for example by keeping it beside the record. — `herdr-app/.local/share/herdr-app-pane/follow.rb:39` → fixed (Follow compares the mtime it read, so a record retired meanwhile cannot stop the launcher)
- [ ] Nit: `Removal#sweep` and the new `Removal#remove_worktree` both spell out "read the record location, run `git worktree remove`, forget the records". Let `sweep` reuse one helper so the order rule lives in one place. — `git/.config/git/worktree-tools/lib/removal.rb:57` → fixed (Removal#sweep reuses removing_worktree for remove-then-forget)
- [ ] Nit: Two `## Proof` lines point at "live: check step 10", but the live check is step 11 of `## Order of work`; step 10 is the amendment. — `docs/changes/lazygit-worktree-vs-main/plan.md:269` → fixed (docs: plan for lazygit-worktree-vs-main points the live checks at step 11)

## Round 8 — 2026-12-17T14:58:27Z — 21587fc9 (codex)

No findings.

## Round 9 — 2026-12-17T15:04:38Z — 21587fc9 (claude)

No REVIEW.md or REVIEW.local.md at the repository root: the default passes ran (Bugs, Security, Compliance, Design). `bin/test` is green (121 files, 0 failed), rubocop reports no offences on the 14 changed Ruby files, and `keys.json` parses. Every round 1–7 finding holds at HEAD; round 6's finding stays dismissed by design.

Bugs: no finding. `Follow#newest` now compares the mtime that `reading` read once, and `Removal#sweep` and `#failure` share `removing_worktree`, which forgets the records only after the directory is gone. `follow.rb` loads `worktree_record.rb` through `require_relative`, which resolves the stow link to the repository. Security: no finding; both record name parts pass `SAFE_NAME`, and the launcher's argv comes only from `keys.json`. Compliance: every test named in `## Proof` exists; no test was weakened, skipped or deleted; the removed test lines are the `LEADER_MAP` rows for `; g` and `; f` and the harness `terminal` helper, both replaced.

- [ ] Nit: The test class comment says `herdr-app-follow` "runs a command in the worktree the agent beside it last made". Since the 2026-12-17 amendment it runs the command in the worktree of the newest fresh record among the agents of the own tab. Round 5 fixed the same words in the launcher header; reword this comment to the tab rule too. — `test/herdr_app_follow_test.rb:12` → fixed (The follow test's class comment states the tab rule)

## Round 10 — 2026-12-17T15:06:47Z — fdd9500a (codex)

No findings.

## Round 11 — 2026-12-17T15:11:56Z — fdd9500a (claude)

No REVIEW.md or REVIEW.local.md at the repository root: the default passes ran (Bugs, Security, Compliance, Design). `git fetch origin` found `origin/main` at the merge base (dca5a17e). `bin/test` is green (121 files, 0 failed), rubocop reports no offences on the 14 changed Ruby files, and `keys.json` parses. HEAD is round 10's SHA; its only change since round 9 is the test class comment that round 9's nit asked for. Every round 1–9 finding holds; round 6's finding stays dismissed by design.

Bugs: no finding. `Window#started_at` answers nil on a refused `hc get` through `Window#terminal`'s rescue, so such a terminal never counts. A record retired between `File.file?` and `File.mtime` raises `SystemCallError`, which `Follow#folder` turns into the pane's folder, as the invariant allows. Security: no finding; both record name parts pass `SAFE_NAME`, the temp file name cannot clash with a record name (a terminal name holds no dot), and commands run as argument lists. Compliance: every test named in `## Proof` exists; no test was weakened, skipped or deleted. Design: no finding. The untracked `herdr-app/.config/herdr-app/mods/` folder is not part of this change.

No findings.
