# Delivery account: statusline-review-state

## Behaviour delivered

After `deliver` opens the pull request and removes the change folder, the Claude Code status line names the pull request's review state from `pr.review_state`: `📝 drafted`, `👀 pending review`, `✅ approved` or `🔁 changes requested`. A missing or unknown state shows `👀 pending review`. The `🎉 shipped` label is gone, and `ChangeFolder.shipped?` is now `ChangeFolder.delivered?`. A change folder's stage label still wins over any review label.

## Evidence

- Piped status-line JSON for each review state, an unknown state and no state into `claude/.claude/statusline-command.rb`; each printed the agreed label.
- `grep` for `shipped` and `🎉` in the script and its test prints nothing.

## Check results

- `ruby claude/.claude/test/statusline_command_test.rb`: 52 runs, 0 failures.
- `bin/test` over every test file except `test/herdr_app_look_test.rb`: 129 files, 0 failed. The excluded file fails on main too, against the herdr-app `sheet-tabs` mod installed on this Mac (known since #322).
- `rubocop --force-exclusion` on both Ruby files: no offenses.
- `markdownlint` no-hardwrap on `plan.md` and `review.md`: clean.

## Review outcome

- Plan critique (fresh Claude): 10 findings, 9 fixed, 1 dismissed (keep the agreed name `delivered?`).
- Code review round 1 (Claude): 1 nit, fixed in "Take the fallback review label from the pending entry".
- Code review round 2 (Claude): no findings.

## Limitations

- No merged state: Claude Code removes `pr` once a pull request merges or closes.
- The live check that this Claude Code version sends `pr.review_state` runs after the pull request is ready.
