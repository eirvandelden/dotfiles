# Review: preflight-node-version-prefix

## Round 1 — 2026-12-02 20:35 UTC — e148b115

No `REVIEW.md` or `REVIEW.local.md` at the repository root; the reviewer's default passes ran. `bin/test test/delivery_preflight_test.rb`: 36 runs, 0 failures. `rubocop` on both changed Ruby files: no offenses.

Bugs: none. The new pattern `/\A(?:node-|v)/` strips one prefix from both sides; `node-26.1.0`, `v26.1.0` and `26.1.0` all reduce to `26.1.0`. With the old `/\Av/` pattern the new test sees `node node-26.1.0 wanted, 26.1.0 active` and fails, so it is a real regression test.

Security: none. The change is one regex on a local file read.

Compliance:

- "A `.node-version` of `node-22.1.0` with `node --version` printing `v22.1.0` passes the runtime check" → `test/delivery_preflight_test.rb` `test_a_node_prefix_in_node_version_matches` (uses 26.1.0, per the plan's decision to move to node 26).
- Proof test `test_a_node_prefix_in_node_version_matches` exists.
- No existing test was weakened: `test_a_node_version_mismatch_is_missing` only moves its stub from `v22.1.0` to `v26.1.0` and keeps its assertion.

Design: no new public method, no call chains, no queries, no glossary `Avoid:` words.

- [ ] Nit: The regression test only refutes a `missing` line. It also passes when the runtime check prints `n/a` or skips `.node-version` entirely. The sibling `test_a_matching_ruby_version_passes` asserts the pass line; `assert_match(/^pass     runtime: .*node 26\.1\.0/, stdout)` would prove the match, as the test name says. — `test/delivery_preflight_test.rb:256` → fixed (test(intent): assert the pass line for a prefixed node version file)
- [ ] Nit: `plan.md` drifted from the delivered work. "In scope" cites the pattern commit as `893a0576`, but the branch holds it as `1f32ce34`. The acceptance criterion and the Proof line still name `node-22.1.0`, while the test uses `node-26.1.0`. — `docs/changes/preflight-node-version-prefix/plan.md:23` → fixed (docs: sync the plan with the delivered commit and node 26 test)

## Round 2 — 2026-12-02 — d974afe7

No `REVIEW.md` or `REVIEW.local.md` at the repository root; the reviewer's default passes ran again. `bin/test test/delivery_preflight_test.rb`: 36 runs, 112 assertions, 0 failures. `rubocop` on both changed Ruby files: no offenses.

Round 1 fixes hold: `test_a_node_prefix_in_node_version_matches` now asserts the `pass` line with `node 26.1.0` (`1f42c83b`), and `plan.md` cites `1f32ce34` and `node-26.1.0` in its acceptance criterion and Proof line (`d974afe7`).

Bugs: none. Security: none. Compliance: the acceptance criterion maps to its Proof test, which passes; no test was weakened. Design: no change since round 1.

No findings.
