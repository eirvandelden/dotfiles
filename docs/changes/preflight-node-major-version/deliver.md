# Delivery account: preflight-node-major-version

## Behaviour delivered

`delivery-preflight` accepts a `.node-version` or `.ruby-version` that names only the leading parts of the active version, on a dot boundary. `26` and `26.15` pass for node 26.15.0; `2` and `26.1` stay `missing`; a full version and a `node-` prefix behave as before. The runtime pass line names the active version (`node 26.15.0`).

## Evidence

- Reproduction test `test_a_major_only_node_version_matches_its_release` committed first (76624fc8), red with `node 26 wanted, 26.15.0 active`.
- Real blocker: this worktree's preflight, run from `journal_administration/.worktrees/mcp-appropriation-gaps`, prints `pass     runtime: ruby 4.0.10; bundle satisfied; node 26.15.0; node_modules match the lockfile`.

## Checks

- Tests: `bin/test`, 123 files, 0 failed; `bin/test test/delivery_preflight_test.rb`, 42 runs, 0 failures.
- Lint: rubocop on both changed Ruby files, markdownlint and no-hardwrap on the plan, lefthook pre-commit on the touched files: all pass.

## Review

Round 1 (Claude reviewer): no findings. Codex not enabled.

## Limitations

- The installed preflight runs from the main dotfiles checkout; deliveries see the fix after the merge and a pull there.
- Local `lefthook --all-files` reports stylelint and shellcheck failures in untouched files; CI Lint on main is green.
