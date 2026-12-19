# Review: manual-action-blocks-agent

## Round 1 — 2026-12-19T21:19:58Z — b5628fe7

Criteria: the repository has no `REVIEW.md` or `REVIEW.local.md`; the reviewer's default Bugs, Security, Compliance and Design passes ran.

Nothing found.

- Bugs: the `>-` folded string in `claude/.claude/core-values.yml` joins to the same text as the new rule 27 bullet; `test/question_rule_mirror_test.rb` proves it. The §7a sub-bullets keep the four existing triggers; `test/autonomy_contract_test.rb` passes.
- Security: prose and configuration only; no secrets, commands or permissions change.
- Compliance:
    - Claude opens `AskUserQuestion` for a manual step and herdr shows `blocked` → delivery evidence `check live-manual-step` at b5628fe7, fresh.
    - The SessionStart output lists the rule → `test/question_rule_mirror_test.rb` hook test (first rule 27 bullet is the new one), green.
    - Codex asks a numbered question → rule 27's header covers Codex's numbered plain-text options; the new bullet sits under it.
    - The autonomous pane and coordinator escalate a manual step → `test/autonomy_contract_test.rb` green; "manual step" is in §7a (`agents/.agents/PLAYBOOK.md:227`), `autonomous-delivery.md:24` and the implement Auto mode (`agents/.agents/skills/implement/SKILL.md:88`).
    - `## Proof` names no new tests; no existing test was weakened, skipped or deleted.
- Design: no code, so no signatures, Demeter chains or queries. The diff does not use the avoided word "manual action"; the branch slug does, but it predates the glossary term and leaves with the change folder.
- Checks: `bin/test` 123 files, 0 failed. `lefthook run pre-commit --all-files` is red only on files this branch does not touch: `stylelint` finds no config for `vscode/styles.css`, and local shellcheck 0.12.0 reports SC2337 in `agents/.agents/skills/rails-upgrade/scripts/fetch-changelogs.sh:392`. Both are outside this change (rule 25: a separate branch).
