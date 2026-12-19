# Delivery account: manual-action-blocks-agent

## Behaviour delivered

- Playbook rule 27 has a new first bullet: when Etienne must do a manual step, the agent asks a question that names the step and any command in backticks. In Claude Code it asks in `AskUserQuestion`, never in the closing reply, so herdr shows the agent as `blocked`. A stage pane in auto mode reports a `Decision needed:` line instead.
- `claude/.claude/core-values.yml` mirrors the bullet first under `questions:`, as a `>-` folded string.
- §7a lists its stop-and-ask triggers as sub-bullets, with "Etienne must do a manual step (rule 27)" added.
- `autonomous-delivery.md` (Escalation line) and the implement skill's Auto mode name the manual step.
- `GLOSSARY.md` holds the term **Manual step**.

## Evidence

- Live check (implement pane t2g6): a throwaway Claude terminal with the worktree playbook appended got a prompt that needs Etienne to run `codex mcp login trek`. The agent opened `AskUserQuestion` naming the step and the command; `hc get` reported `blocked`, kind `question`. The pane recorded the status as `passed`, which the evidence script does not count; the coordinator re-recorded the same observation as `pass` without re-running it.

## Check results

- `bin/test`: all files green (123 files at review time).
- `lefthook run pre-commit` on the five changed files: yamllint and no-hardwrap pass.
- `lefthook run pre-commit --all-files` is red only on files this change does not touch: stylelint has no config for `vscode/styles.css`, and local shellcheck 0.12.0 reports SC2337 in `agents/.agents/skills/rails-upgrade/scripts/fetch-changelogs.sh:392`. CI on main is green; this is a local-tooling follow-up for a separate branch.

## Review outcome

- Round 1 (Claude reviewer, b5628fe7): no findings. Codex review not run (`Codex: no`).

## Limitations

- The rule is advice; no hook enforces it.
- Codex's herdr state while it waits on a numbered question is not verified.
- The rule is live in every session only after merge, through the stowed links.

## Follow-ups for separate branches

- `delivery-evidence record` accepts a `--status` value other than `pass` or `fail`.
- The local `--all-files` lint failures above.
- `test_playbook_lists_the_four_escalation_triggers` now covers five triggers; its name is stale.
