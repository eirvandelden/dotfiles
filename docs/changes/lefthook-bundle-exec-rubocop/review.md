# Review: lefthook-bundle-exec-rubocop

## Round 1 — 2026-12-10T14:58Z — 490c8032

No REVIEW.md or REVIEW.local.md at the repository root: the reviewer defaults apply. Bugs and Security: nothing found. Compliance: both acceptance criteria and all five Proof tests exist in `test/lefthook_rubocop_runner_test.rb` and pass; no test was weakened, skipped or deleted. Design: no production Ruby, no glossary `Avoid:` word. `bin/test`: 129 of 131 files green; `test/herdr_app_look_test.rb` (known local failure) and `test/mobile_tooling_test.rb` (MOBILEBUILDMCP_SENTRY_DISABLED missing from the Codex config) fail outside this diff. `rubocop` and `yamllint` are green on the touched files.

- [x] Nit: The runner conditional is copied verbatim into two jobs, so a later edit to one can drift from the other; a YAML anchor or one shared line would keep them in step — `lefthook.yml:237` → fixed (test: cover the pre-commit job without rubocop in the lock and keep both runner lines equal)
- [x] Nit: The "lock without rubocop" criterion says "each job", but only the pre-push job has a test for it; the pre-commit copy is unproven — `test/lefthook_rubocop_runner_test.rb:51` → fixed (test: cover the pre-commit job without rubocop in the lock and keep both runner lines equal)

## Round 2 — 2026-12-10 — 94854129

No REVIEW.md or REVIEW.local.md at the repository root: the reviewer defaults apply. Both round 1 nits hold: `test_pre_commit_uses_plain_rubocop_when_the_lock_omits_it` covers the pre-commit copy, and `test_both_jobs_choose_the_runner_with_the_same_line` keeps the two runner lines equal. Bugs: the `^    rubocop (` pattern matches the specs entry in seven real project locks under `~/Developer` and also matches GIT and PATH sections; lefthook runs both jobs from the repository root, where `Gemfile.lock` lives. Security: nothing found. Compliance: both acceptance criteria hold; all Proof tests exist and pass (the planned `test_uses_plain_rubocop_when_the_lock_omits_it` became one test per job). Design: configuration only, no objects change. `bin/test`: 129 of 131 files green; `test/herdr_app_look_test.rb` and `test/mobile_tooling_test.rb` fail outside this diff, as in round 1. `rubocop` and `yamllint` are green on the touched files.

No findings.
