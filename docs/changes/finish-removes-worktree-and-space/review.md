# Review: finish-removes-worktree-and-space

## Round 1 — 2026-12-02T19:52:41Z — 0b68acc8

The repository has no `REVIEW.md` or `REVIEW.local.md`; this round runs the four passes of the `new-repo-setup` template (`agents/.agents/skills/new-repo-setup/references/REVIEW.md`). Bugs, Security and Compliance found nothing Important. Every Proof test exists, the eight touched test files pass (240 runs, 0 failures), no existing test lost an assertion, and every planned file changed as the plan said. `hc wait <own terminal> --timeout 2` was checked live: it blocks while the caller works and returns `reason: timeout` with exit 0. The herdr-app sandbox live check (Order of work, step 9) is a `deliver` gate, not part of this diff.

- [ ] Nit: The `Retirement#initialize` signature types `repository`, `sweep` and `detach` as `untyped`; the plan signed them `WorktreeTools::Repository`, `WorktreeTools::Sweep` and `^() -> void` — `agents/.agents/skills/finish/scripts/retirement.rb:12` → → fixed (ab98ab69: typed as the plan signs them)
- [ ] Nit: `remove_worktree` repeats the "MERGED and HEAD at the PR head" test that `removable?` already ran, so the rule lives in two places and each removal costs one more `git rev-parse`; pass the answer down instead — `git/.config/git/worktree-tools/lib/sweep.rb:153` → → fixed (a5dfadc9: the PR-head answer passes down, one rev-parse gone)
- [ ] Nit: `RetireReport#started` does not rescue `SystemCallError` like `record` does; an unwritable retire log ends the detached run before any outcome line or notify, which breaks invariant 9 silently — `agents/.agents/skills/finish/scripts/retirement.rb:102` → → fixed (e543500d: started rescues SystemCallError)
- [ ] Nit: A non-numeric `RETIRE_DELAY` or `RETIRE_WAIT` raises `ArgumentError` from `Float()` with a backtrace; the `retire` CLI rescues only `Refused` and `SystemCallError`, so it never prints `retire: <reason>` for it — `agents/.agents/skills/finish/scripts/retirement.rb:13` → → fixed (e34489d2: Retirement.seconds raises Refused, CLI prints retire: reason)
- [ ] Nit: `Sweep` is now 236 lines, far over the ~100-line class target; the plan's Risks said to extract a collaborator (for example the `refusal`/`retire` pair) when review flags it — `git/.config/git/worktree-tools/lib/sweep.rb:10` → → fixed (a5dfadc9: Removal extracted into lib/removal.rb, Sweep 236 to 163 lines)

## Round 2 — 2026-12-02T20:11:48Z — 30a42913

This round reviews the round-1 fixes plus `c42d8d2d` (`hc wait` only for an agent terminal), `a5dfadc9` (`Removal` extracted) and `a03a0155` (the admin-directory probe). Bugs and Security found nothing Important. Compliance: every Proof test exists, including the two new read-only and shell-caller tests; no existing test lost an assertion; the eight touched test files pass (0 failures); rubocop and the no-hardwrap markdownlint pass on every changed file. All five round-1 findings are closed and hold in the code.

- [ ] Nit: `Removal` (five public methods), `Sweep#write_blocker` and `Retirement.seconds` are public but `plan.md`'s `### Signatures` does not sign them; the Design decisions name the probe but not these methods — `git/.config/git/worktree-tools/lib/removal.rb:9` → → fixed (bb39b1ad: all signed in plan.md; each is called across classes, so none narrows)
- [ ] Nit: The pull sweep now probes the admin directory too (`Removal#sweep`), but no test covers that path; only `Sweep#retire` and `retire` have read-only tests — `git/.config/git/worktree-tools/lib/removal.rb:52` → → fixed (bca5252b: test_the_pull_sweep_keeps_a_merged_worktree_whose_admin_directory_is_read_only)
- [ ] Nit: The probe's text is retire-specific, so the pull-hook sweep and `worktree-create` warn "run retire outside the Codex sandbox, worktree kept" to a user who never ran `retire` — `git/.config/git/worktree-tools/lib/removal.rb:77` → → fixed (bca5252b: neutral probe text, Retirement adds the retire hint)

## Round 3 — 2026-12-02T20:19:53Z — bb39b1ad

This round reviews `bca5252b` (neutral probe text, the agent-wait announcement, the pull-sweep probe test) and `bb39b1ad` (signatures in `plan.md`). Bugs, Security and Compliance found nothing Important. All three round-2 findings are closed and hold in the code: `Removal#write_blocker` answers `cannot write <admin>` alone, `Retirement#run` adds the retire hint, `test_the_pull_sweep_keeps_a_merged_worktree_whose_admin_directory_is_read_only` covers the pull path, and `plan.md` signs `Removal`, `Sweep#write_blocker` and `Retirement.seconds`. The eight touched test files pass (41 runs, 0 failures); rubocop passes on every changed Ruby file.

- [ ] Nit: `retire_later` now calls `wait_for_agent?` in the announcement, before `@detach.call` and outside `wait_for_caller`'s `rescue SystemCallError`; with `HC_TERMINAL_ID` set and no `hc` binary, `agent?` raises `Errno::ENOENT` and `retire` refuses with `retire: No such file or directory - hc` instead of going straight to the delay as before `bca5252b`. Nothing is removed, but the message names no cause; rescue `SystemCallError` in `agent?` (answer false) — `agents/.agents/skills/finish/scripts/retirement.rb:94` → fixed (e132b20f: agent? rescues SystemCallError, a missing hc means a shell caller)

## Round 4 — 2026-12-02T20:28:09Z — e132b20f

This round reviews `e132b20f` (`Retirement#agent?` rescues `SystemCallError`) on top of the full diff against `origin/main`. Bugs, Security, Compliance and Design found nothing. The round-3 finding is closed and holds in the code: with `HC_TERMINAL_ID` set and no `hc` binary, `agent?` answers false, the announcement prints without the agent wait, and `wait_for_caller` skips `hc wait`; `test_treats_a_missing_hc_as_a_shell_caller` proves the worktree goes after the delay. `agent?` is private, so it needs no plan signature. The eight touched test files pass (8 files, 0 failed); rubocop passes on `retirement.rb`, `retire` and `test/finish_retire_test.rb`.

No open findings.
