# Review: preflight-node-major-version

## Round 1 — 2026-12-19T19:50Z — 5bdba588

Nothing found. Bugs, Security, Compliance and Design passes run against the defaults (the repository has no REVIEW.md). `bin/test` (123 files) and rubocop on both changed files are green.

Compliance, each acceptance criterion against its test:

- `26` with node v26.15.0 passes and names `node 26.15.0` → `test_a_major_only_node_version_matches_its_release`
- `26.15` passes → `test_a_major_and_minor_node_version_matches_its_release`
- `2` is missing → `test_a_node_major_that_only_shares_a_digit_is_missing`
- `26.1` is missing → `test_a_node_minor_that_only_shares_a_digit_is_missing`
- Ruby major and minor passes → `test_a_major_and_minor_ruby_version_matches_its_release`
- `99.0.0` stays missing → `test_a_node_version_mismatch_is_missing` (existing, unchanged)
- `node-26.1.0` still passes → `test_a_node_prefix_in_node_version_matches` (existing, unchanged)

Every test named in Proof exists. No existing test was weakened, skipped or deleted. The journal worktree check is delivery evidence, not a test; `deliver --check` covers it.

Design: `version_matches?` matches the signed signature and carries an inline RBS comment. No Law of Demeter chain, no query loop, no glossary `Avoid:` word. Edge cases in Out of scope (empty file, more than one line, `node-v26`) still report missing under the new rule.
