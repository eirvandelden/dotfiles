# Plan: Accept a node- prefix in .node-version during preflight

Author: Etienne van Delden de la Haije. Status: accepted (2026-12-02). Type: bugfix. Delivery: step-by-step.

## Problem

`delivery-preflight` reports the node runtime missing when `.node-version` reads `node-22.1.0`, because it only strips a leading `v`.

## Proposed outcome

A `.node-version` of `node-26.1.0` matches `node --version` output `v26.1.0`, the same as `v26.1.0` or `26.1.0` do.

## Affected users and systems

Anyone running the `plan` skill's `delivery-preflight` in a repository whose `.node-version` uses the `node-` prefix.

## Constraints

None.

## In scope

The prefix pattern in `node_runtime` (already committed as `1f32ce34`), a regression test, and the lone `v22.1.0` stub in `test/delivery_preflight_test.rb` moving to `v26.1.0` to match the pinned node 26.

## Out of scope

Other runtimes, other version files, any other preflight check. The multi-version fixtures in `test/node_path_order_test.rb` and `test/rv_ci_fallback_test.rb` stay: they differ on purpose to test version selection.

## Acceptance criteria

- A `.node-version` of `node-26.1.0` with `node --version` printing `v26.1.0` passes the runtime check.

## Decisions

- Accept `node-` beside `v` — the prefix is a valid `.node-version` form; no reason given beyond the bug report.
- Move only the lone stub to node 26 — the repository pins node 26; multi-version fixtures test selection and stay.

## Open questions

None.

## Design

### Domain terms

Not affected: no new terms.

### Diagrams

Not affected: one regex changes.

### Signatures

Not affected: no signature changes.

Not checked: this repository declined Steep and rbs_rails.

### Complexity

Not affected: one regex match.

### Invariants

Not affected.

### Alternatives

Normalising the file content before the call: rejected, the regex already handles the `v` prefix.

## Design decisions

None.

## Integration points

None.

## Files that change

- `agents/.agents/skills/plan/scripts/delivery-preflight` — the prefix pattern (committed).
- `test/delivery_preflight_test.rb` — regression test; the node stub moves to `v26.1.0`.

## Order of work

1. Add the regression test. Revert the pattern locally, watch it fail, restore the pattern, watch it pass.

## Risks

None known.

## Proof

- A `node-26.1.0` file passes → `test/delivery_preflight_test.rb` `test_a_node_prefix_in_node_version_matches`

Test setup: the existing stub `node` and a `.node-version` file in the temp repo.

---
Domain skills applied: None.
