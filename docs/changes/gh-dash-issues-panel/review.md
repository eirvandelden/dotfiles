# Review: gh-dash-issues-panel

## Round 1 — 2026-12-02T13:05:58Z — 48074fad

No REVIEW.md or REVIEW.local.md at the root: the reviewer defaults apply. Checks run: `bin/test` on the four touched or related test files (green), shellcheck on the launcher, yamllint on both layers and rubocop on both test files (all clean).

Bugs: none found. Security: none found (`GH_REPO` comes from a constrained regex match and only reaches an environment variable). Design: no Ruby production code; no glossary `Avoid:` word in code, comments or tests ("upstream" names the real remote, not the **Origin repo**).

Compliance:

- `; i` in a dotfiles clone opens "Open issues" plus the stowed sections, limited to origin → `test_limits_the_pane_to_an_ssh_origin`, `test_limits_the_pane_to_an_https_origin`, `test_the_repo_layer_lists_open_issues_then_the_stowed_issue_sections`, `test_the_repo_layer_leaves_every_issue_section_to_smart_filtering`.
- `; shift-i` opens the same in a tab named "issues" → `test/herdr_app_keys_test.rb` `LEADER_MAP` rows.
- A fork follows origin, not upstream → `test_follows_origin_over_upstream_in_a_fork`, `test_origin_replaces_an_inherited_gh_repo`.
- `~` or an off-GitHub origin opens the unfiltered stowed sections → `test_falls_back_outside_a_repository`, `test_falls_back_without_an_origin_remote`, `test_falls_back_when_origin_is_off_github`, `test_the_fallback_clears_an_inherited_gh_repo`, `test_the_fallback_layer_lists_the_stowed_issue_sections_unfiltered`.
- Stowed keys and PR sections carry through → `test_both_layers_leave_the_pager_keybindings_and_pr_sections_to_the_stowed_config`.
- Quitting gh-dash leaves a shell → manual check after restow, as the plan's Proof says; no automated test.
- Every test named in `## Proof` exists. No existing test was weakened, skipped or deleted.

Findings:

- [ ] Nit: The header comment says every section is limited to origin, but the plan's decision says stowed PR sections with `org:` or `user:` may still show other repositories; say "every issue section" — `herdr-app/.local/bin/herdr-app-issues:2` → fixed (Say the launcher limits the issue sections to origin)
- [ ] Nit: The test's class comment repeats the same claim ("limits every section to origin"); narrow it to the issue sections — `test/herdr_app_issues_test.rb:10` → fixed (Say the launcher limits the issue sections to origin)
- [ ] Nit: An https origin with a trailing slash (`https://github.com/owner/name/`) misses the regex and silently opens the fallback; allow an optional trailing `/` or record it as out of scope beside SSH host aliases — `herdr-app/.local/bin/herdr-app-issues:8` → fixed (Accept an https origin with a trailing slash)

## Round 2 — 2026-12-02T13:35:11Z — 88dea2f7

No REVIEW.md or REVIEW.local.md at the root: the reviewer defaults apply. Checks run: full `bin/test` (127 files, 2209 runs, 0 failures, 0 errors), shellcheck on the launcher, yamllint on both layers and rubocop on both test files (all clean). The diff holds no work references.

Round 1 fixes hold: the launcher header and the test class comment now say "every issue section"; the https regex accepts a trailing `/`, and `test_limits_the_pane_to_an_https_origin` covers it.

Bugs: none found. Security: none found (`GH_REPO` comes from a constrained regex match and only reaches an environment variable; `gh` gets quoted argv through `exec`). Design: no Ruby production code; no glossary `Avoid:` word in code, comments or tests.

Compliance: unchanged from round 1. Every acceptance criterion maps to a named test or the planned manual check, and every test named in `## Proof` exists. No test was weakened, skipped or deleted.

Findings: none.
