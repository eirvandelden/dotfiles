# Plan: The delivery preflight accepts a major-only .node-version

Author: Etienne van Delden de la Haije. Status: accepted (2026-12-19). Type: bugfix. Delivery: autonomous. Codex: no.

## Problem

`delivery-preflight` blocks an autonomous delivery in a repository whose `.node-version` names only a major version. `journal_administration` holds `26`, chnode selects `~/.nodes/node-26` (node 26.15.0), and the preflight reports `missing  runtime: node 26 wanted, 26.15.0 active`. The machine runs the right Node, yet the delivery cannot start.

Cause: `version_runtime` in `agents/.agents/skills/plan/scripts/delivery-preflight` compares the file's version and the active version as exact strings. chnode (`chnode_match`) picks a node whose folder name contains the requested text, and the install task names the folder after `node/.node-version` (`install_node_runtime` and `node_prefix_for` in `install/utils.sh`), which holds `26`, so this machine has `~/.nodes/node-26`. So a major-only `.node-version` is the convention, and the exact comparison rejects it.

## Proposed outcome

A `.node-version` of `26` passes the runtime check when node 26.15.0 is active. A real mismatch still blocks the delivery.

## Affected users and systems

- Etienne and every coordinator that runs the delivery preflight, in any repository.
- `agents/.agents/skills/plan/scripts/delivery-preflight` and `test/delivery_preflight_test.rb`.

## Constraints

- A version that does not match must stay `missing`: the preflight never turns a blocker into a pass by guessing.
- Approved permissions: none needed. No gems, packages, system tools, destructive migrations or deploy files.

## In scope

- The version comparison in `version_runtime`, used by the Ruby and Node runtime checks.
- The runtime pass line names the active version instead of the wanted one (`node 26.15.0`, not `node 26`), for Ruby and Node.

## Out of scope

- Pinning `.node-version` in `journal_administration`: rejected, chnode would then find no node, because only `~/.nodes/node-26` exists.
- chnode, the Node install task and `node/.node-version`.
- The bundle and `node_modules` checks.
- Version-file edge cases whose behaviour stays as today: an empty or blank `.node-version` reports `missing` (chnode skips it instead); a file with more than one line reports `missing` (chnode reads only the first); `node-v26` keeps its `v` and reports `missing`.

## Acceptance criteria

- `.node-version` holds `26` and node v26.15.0 is active: the preflight prints `pass     runtime:` with `node 26.15.0`.
- `.node-version` holds `26.15` and node v26.15.0 is active: the runtime check passes.
- `.node-version` holds `2` and node v26.15.0 is active: the runtime check is `missing` (a prefix counts only up to a dot).
- `.node-version` holds `26.1` and node v26.15.0 is active: the runtime check is `missing` (`26.1` is not a leading part of `26.15.0`).
- `.ruby-version` holds the active Ruby's major and minor version (for example `4.0` for 4.0.10): the runtime check passes.
- `.node-version` holds `99.0.0` and node v26.1.0 is active: the runtime check stays `missing` (existing test).
- `.node-version` holds `node-26.1.0` and node v26.1.0 is active: it still passes (existing test).

## Decisions

- Fix the preflight's version match instead of pinning `.node-version` to `26.15.0` — the pin breaks chnode, whose folders are named per major version; the preflight is what compares too strictly.
- Deliver autonomously without Codex — no reason given.

## Open questions

None.

## Design

### Domain terms

- **Wanted version**: the version a project file (`.node-version`, `.ruby-version`) names, without its `node-`, `v` or `ruby-` prefix.
- **Active version**: what the runtime reports (`node --version`, `RUBY_VERSION`).
- A wanted version matches when it equals the active version, or names its leading parts: `26` and `26.15` match `26.15.0`; `2` and `26.1` do not.

### Diagrams

Not affected: one private comparison inside one script; no objects or tables change.

### Signatures

`agents/.agents/skills/plan/scripts/delivery-preflight` — answers whether this machine can finish an autonomous delivery unattended.

```ruby
# Whether the active version is the wanted one, or a release of it when the wanted version names only its leading parts
#: (String wanted, String actual) -> bool
def version_matches?(wanted, actual) = actual == wanted || actual.start_with?("#{wanted}.")
```

`version_runtime` keeps its signature and calls `version_matches?`. On a pass it reports the active version (`node 26.15.0`), so the line shows what runs.

Not checked: the dotfiles repository has no Steepfile; the inline RBS comments document the types.

### Complexity

Not affected: one string comparison per runtime file, no new commands.

### Invariants

1. A wanted version that is not the active version or one of its leading parts reports `missing`. Enforced by `version_matches?` → `test_a_node_version_mismatch_is_missing`, `test_a_node_major_that_only_shares_a_digit_is_missing`, `test_a_node_minor_that_only_shares_a_digit_is_missing`.

### Alternatives

- **Prefix match on a dot boundary** (chosen): small. It checks the wanted version against the node that runs; it does not copy chnode's matching, which looks for the text anywhere in a folder name.
- **Substring match, as `chnode_match` does** (rejected): `2` would match `26.15.0`, so the preflight would pass where chnode might pick another node.
- **Ask chnode which node it selects** (rejected): the preflight runs outside an interactive zsh, where chnode's functions are not loaded.

## Design decisions

- The prefix rule applies to `.ruby-version` too, because `ruby_runtime` and `node_runtime` share `version_runtime`. A full Ruby version still matches exactly as before. Not asked: a bugfix default; a partial `.ruby-version` was already a false blocker in the same way. `test_a_major_and_minor_ruby_version_matches_its_release` covers it.

## Integration points

- Every autonomous delivery calls `delivery-preflight` through the `plan` skill (`autonomous-delivery.md`) and `start-delivery`.

## Files that change

- `agents/.agents/skills/plan/scripts/delivery-preflight` — `version_matches?`; `version_runtime` uses it and reports the active version on a pass.
- `test/delivery_preflight_test.rb` — the regression test and the boundary tests.

## Order of work

1. Write `test_a_major_only_node_version_matches_its_release`, run it, watch it fail with `node 26 wanted, 26.15.0 active`. Commit it alone with `Reproduction: committed` appended to this plan.
2. Add `version_matches?` and use it in `version_runtime`; the regression test turns green.
3. Add the boundary tests for `26.15`, `2` and `26.1`, and the Ruby major-and-minor test.
4. Run `bin/test test/delivery_preflight_test.rb`, then `bin/test` and the linters through `delivery-evidence`.
5. Run this worktree's copy of the script from `journal_administration/.worktrees/mcp-appropriation-gaps` (it reads the repository it runs in): the runtime line passes. Record it with `delivery-evidence record --kind check`.

## Risks

- A wanted `26` also passes for node 26.0.0 when a project needs a later 26.x feature. Accepted: the file names only the major, so any 26.x is what it asks for.
- The installed preflight runs from the main dotfiles checkout through `~/.claude` symlinks, so other deliveries see the fix only after this change merges. The evidence for this change runs the worktree's copy instead.

## Proof

- Major-only version passes → `test/delivery_preflight_test.rb` `test_a_major_only_node_version_matches_its_release`
- Major.minor version passes → `test/delivery_preflight_test.rb` `test_a_major_and_minor_node_version_matches_its_release`
- A shared digit is not a prefix → `test/delivery_preflight_test.rb` `test_a_node_major_that_only_shares_a_digit_is_missing`
- A minor that only shares a digit is not a prefix → `test/delivery_preflight_test.rb` `test_a_node_minor_that_only_shares_a_digit_is_missing`
- A Ruby major and minor version passes → `test/delivery_preflight_test.rb` `test_a_major_and_minor_ruby_version_matches_its_release`
- A mismatch stays missing → `test/delivery_preflight_test.rb` `test_a_node_version_mismatch_is_missing` (existing)
- A `node-` prefix still passes → `test/delivery_preflight_test.rb` `test_a_node_prefix_in_node_version_matches` (existing)
- Invariant: a version that does not match reports missing, enforced by `version_matches?` → `test_a_node_version_mismatch_is_missing`, `test_a_node_major_that_only_shares_a_digit_is_missing`, `test_a_node_minor_that_only_shares_a_digit_is_missing`
- The real blocker clears → check: this worktree's `agents/.agents/skills/plan/scripts/delivery-preflight`, run from `journal_administration/.worktrees/mcp-appropriation-gaps`, prints `pass     runtime:` with `node 26.15.0`

Per changed file, the unit tests expected:

- `agents/.agents/skills/plan/scripts/delivery-preflight`: the six node tests and the Ruby test above; the existing Ruby runtime tests stay green.

Test setup: the existing stubs in `test/delivery_preflight_test.rb`: a `.node-version` written into the temporary repository and `install_stub("node", "echo v26.15.0")`.

---
Domain skills applied: ruby-style, software-design.

## Critique

### Round 1 (fresh Claude, opus)

- The chosen alternative claimed the dot-boundary rule matches how chnode names a node; `chnode_match` is a substring match → fixed (Alternatives now says the preflight checks the running node and does not copy chnode's matching)
- Order step 5 ran the check before the merge while Risks and Proof said the fix arrives only after it → fixed (step 5 and the Proof check run this worktree's copy from the journal worktree; Risks reworded)
- The Ruby partial-version behaviour change had no test → fixed (criterion and `test_a_major_and_minor_ruby_version_matches_its_release` added)
- The minor-version boundary (`26.1` against `26.15.0`) had no test, so a major-only fix would pass → fixed (criterion and `test_a_node_minor_that_only_shares_a_digit_is_missing` added)
- In scope left out the changed pass line → fixed (In scope names it)
- Edge cases unmentioned: empty file, more than one line, `node-v26` → fixed (Out of scope names each, with today's behaviour)
- "The dotfiles install one folder per major version" was inaccurate; the folder follows `node/.node-version` → fixed (Problem reworded)
- The plan ran one test file with `ruby test/...` instead of `bin/test` → fixed (Order step 4 uses `bin/test`)

Reproduction: committed
