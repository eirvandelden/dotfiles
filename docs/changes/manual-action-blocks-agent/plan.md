# Plan: An agent that needs a manual step shows as blocked

Author: Etienne van Delden de la Haije. Status: accepted (2026-12-19). Type: chore. Delivery: autonomous. Codex: no.

## Problem

When an agent needs Etienne to do a manual step (a login, a 1Password unlock, a command that needs his secrets), it ends its turn with prose. herdr then reports the agent as `done` or `idle`, not as waiting. herdr-app shows no "Needs you", plays no attention sound and does not stop a parent's `hc wait`. The step and the agent stall unseen.

## Proposed outcome

An agent that needs a manual step asks a question that names the step and any command in backticks. In Claude Code that question is an open `AskUserQuestion` dialog, so herdr reports `blocked` (kind `question`) and herdr-app shows "Needs you", ranks the space and tab as blocked, plays the attention sound and stops a parent's `hc wait`. Codex asks the same question as numbered plain-text options. An autonomous stage pane reports a `Decision needed:` line instead, and the coordinator stops and asks Etienne.

## Affected users and systems

- Etienne, who watches agents in herdr-app.
- Every Claude Code and Codex session: both read the playbook; Claude also gets `core-values.yml` from the SessionStart hook.
- Autonomous delivery: the coordinator (`plan` skill's `references/autonomous-delivery.md`) and the implement stage pane (`implement` skill, Auto mode).

## Constraints

- Verified 2026-12-18 with a throwaway Claude Code 2.1.345 terminal: while an `AskUserQuestion` dialog is open, `hc get` reports `{"app":"claude-code","state":"blocked","kind":"question",...}`. herdr-app then shows "Needs you", ranks space and tab as blocked, plays the attention sound and stops a parent's `hc wait`.
- herdr-core states: `idle`, `working`, `done`, `blocked`, `error`; `blocked` kinds `permission`, `question`, `auth`.
- The playbook source is `agents/.agents/PLAYBOOK.md`; `claude/.claude/PLAYBOOK.md` and `codex/.codex/PLAYBOOK.md` link to it.
- `test/question_rule_mirror_test.rb` requires the rule 27 bullets to equal the `questions:` list in `core-values.yml`, line for line and in order. Its hook test checks that the first rule 27 bullet is in the SessionStart output.
- `test/autonomy_contract_test.rb` matches four escalation phrases anywhere in §7a, and "Decision needed:", "dependency" and "three failed attempts" in the implement skill's Auto mode; they must stay.
- `question_wording.rb` checks question and label text outside backticks only, so a command outside backticks can trip it (`ssh -i` holds "i").
- `yamllint` warns on lines over 120 characters; long `core-values.yml` bullets use `>-` folded strings.
- Playbook rule 1 (Simplified Technical English, at most 20 words a sentence), rule 26 (one line per paragraph), rule 27 (question shape).
- §7a: stage panes work in `auto` mode and never wait for Etienne; they raise problems as `Decision needed:` lines.
- Configuration has no tests. Existing tests stay green.
- Permissions approved for this change: none needed (no dependency, system tool, migration or deploy file).

## In scope

- One new bullet, first under rule 27, and the same text first under `questions:` in `core-values.yml`, as a `>-` folded string.
- §7a: split the "Stop and ask Etienne one concrete question when" triggers into sub-bullets and add the manual step.
- `agents/.agents/skills/plan/references/autonomous-delivery.md`: add the manual step to its Escalation line.
- `agents/.agents/skills/implement/SKILL.md`, Auto mode: a manual step is a `Decision needed:` line.
- `GLOSSARY.md`: the term **Manual step**.

## Out of scope

- Any hook, including a Stop hook that catches a manual step written as prose.
- Any change to herdr, herdr-core, herdr-app or their mods; a new herdr state or `blocked` kind (worth an upstream request later).
- Verifying or changing Codex's herdr state while it waits on a numbered question.
- A `! cmd` hint in the rule.
- Renaming `test_playbook_lists_the_four_escalation_triggers`.
- The review and code-review skills' Auto modes.

## Acceptance criteria

- A Claude session that needs Etienne to log in to TREK opens `AskUserQuestion` with a question such as "Etienne runs `codex mcp login trek` and logs in on TREK's consent screen. Is the login done?", with labels such as "Continue after the login" and "Stop the task". It does not end its turn with "Please run …". herdr shows it as `blocked`.
- The SessionStart core-values output lists the manual-step rule under `questions:`.
- A Codex session that needs Etienne to log in asks a numbered question that names the step and the command in backticks.
- An autonomous implement pane that needs a manual step reports a `Decision needed:` line; the coordinator then stops and asks Etienne one concrete question.

## Decisions

- When Etienne must do a manual step, the agent opens `AskUserQuestion` that names the step, instead of ending its turn with prose. — The agent then is plainly `blocked` in herdr; no new state, no code in herdr.
- The rule goes in the playbook and is mirrored in `claude/.claude/core-values.yml`. — Etienne's request; `core-values.yml` survives compaction.
- Add a bullet under rule 27. — The existing mirror test proves parity; no new test or section.
- Add manual steps to §7a's stop-and-ask list. — The list already defines when an autonomous pane may wait; §7a and the new rule then agree.
- Codex asks a numbered question too. — One rule for both tools; Codex's herdr state stays unverified and out of scope.
- The question names the exact command; the rule says nothing about `!`. — Simplest; the command stays copyable.
- Ship the rule alone, no Stop hook. — A hook cannot tell a manual step from prose reliably.
- Deliver autonomously without Codex. — Etienne's choice; a fresh Claude critiques the plan and Claude alone reviews.

## Open questions

None.

## Design

### Domain terms

- **Manual step** (new) — a step Etienne does himself because the agent lacks his access, such as a login, a 1Password unlock or a command that needs his secrets. An agent asks a question that names it. Avoid: manual action.

### Diagrams

Not affected: prose rules, no objects.

### Signatures

Not affected: no code.

### Complexity

Not affected: no code.

### Invariants

- The rule 27 bullets equal `core-values.yml` `questions:`, enforced by `test/question_rule_mirror_test.rb`.
- §7a keeps its four existing escalation triggers, and the implement Auto mode keeps its phrases, enforced by `test/autonomy_contract_test.rb`.

### Alternatives

- A new numbered rule 28 with its own core-values section — rejected: no test would check its mirror.
- An `hc label` mark plus cloned mods — rejected in the brainstorm: clones lose herdr updates.
- A hook that writes its own OSC 7501 `blocked` report — rejected in the brainstorm: Claude Code overwrites it at turn end.

## Design decisions

- No architect agents ran: the change has no objects or code, and the brainstorm already weighed the designs.
- Stage panes keep "never wait for Etienne": the rule tells a pane in auto mode to report a `Decision needed:` line, and the coordinator asks. This keeps §7a and the new rule consistent.
- The rule names `AskUserQuestion` itself, because `core-values.yml` prints the bullets without rule 27's header.
- The ban on ending a turn in prose applies to Claude Code only; Codex's numbered question is plain text by design.

## Integration points

- The SessionStart hook `claude/.claude/hooks/core-values.rb` prints `core-values.yml`.
- `question-wording-guard.rb` checks every `AskUserQuestion` the rule produces.
- herdr reads Claude Code's own `blocked`/`question` report; nothing here changes it.

## Files that change

- `agents/.agents/PLAYBOOK.md`:
    - Rule 27 gets a first bullet: `When Etienne must do a manual step, ask a question that names the step and any command in backticks. In Claude Code, ask it in \`AskUserQuestion\`, never in the closing reply. herdr then shows the agent as \`blocked\`. A stage pane in auto mode reports a \`Decision needed:\` line instead.`
    - §7a: the stop-and-ask bullet becomes `Stop and ask Etienne one concrete question when:` with one sub-bullet per trigger: the four existing ones, plus `Etienne must do a manual step (rule 27);` after the permission trigger.
- `claude/.claude/core-values.yml` — the same rule 27 text, first under `questions:`, as a `>-` folded string with lines under 120 characters.
- `agents/.agents/skills/plan/references/autonomous-delivery.md` — the Escalation line adds "Etienne must do a manual step".
- `agents/.agents/skills/implement/SKILL.md` — Auto mode gets a bullet: `A manual step (playbook rule 27) is a \`Decision needed:\` line that names the step and any command.`
- `GLOSSARY.md` — the **Manual step** entry, in alphabetical order.

## Order of work

1. Edit rule 27 and `core-values.yml` together. Run `bin/test test/question_rule_mirror_test.rb`.
2. Edit §7a, `autonomous-delivery.md` and the implement Auto mode. Run `bin/test test/autonomy_contract_test.rb`.
3. Add the glossary term.
4. Run `bin/test` and `lefthook run pre-commit --all-files` through `delivery-evidence run`.
5. Run the live check in Proof and record it with `delivery-evidence record --kind check`.

## Risks

- A stage model may still end with prose: the rule is advice, not enforcement. A repeat goes into playbook §8.
- The test name `..._four_escalation_triggers` reads stale with five triggers. Left as is; out of scope.
- The new rule is live in every session only after this merges and the stowed links point at main.
- The live check depends on the model following an appended playbook; a miss there is a finding, not a skip.

## Proof

- Claude asks a question for a manual step, and herdr shows it as blocked → check: start a throwaway terminal with `hc run --bg --no-parent --no-notify` in a scratch folder, run `claude --model sonnet --append-system-prompt-file <worktree>/agents/.agents/PLAYBOOK.md` with a prompt that needs Etienne to run `codex mcp login trek`; confirm the agent opens `AskUserQuestion` and `hc get` reports `blocked`/`question`; stop the terminal by its id; record with `delivery-evidence record --kind check`.
- The SessionStart output lists the rule → check: `bin/test test/question_rule_mirror_test.rb` (its hook test checks the first rule 27 bullet, which is the new one).
- Codex asks a numbered question → check: rule 27's header already covers "Codex's numbered plain-text options"; read the rendered rule.
- The autonomous pane and coordinator escalate a manual step → check: `bin/test test/autonomy_contract_test.rb` passes; §7a, `autonomous-delivery.md` and the implement Auto mode each hold "manual step".
- Whole suite and linters → check: `bin/test`; `lefthook run pre-commit --all-files`.

Per changed file, the unit tests expected: none (configuration).

Test setup: none.

---
Domain skills applied: glossary, dotfiles-maintenance.

## Critique

### Round 1 (Claude, opus)

- The core-values mirror prints the bullets without rule 27's header, so "ask a question" does not name `AskUserQuestion` → fixed (the bullet names `AskUserQuestion`)
- The rule made stage panes in auto mode wait, against §7a's "never wait for Etienne" → fixed (the bullet sends a stage pane's manual step to a `Decision needed:` line; the implement Auto mode gets a bullet)
- `autonomous-delivery.md` repeats the escalation list with four triggers, so the coordinator would not stop → fixed (its Escalation line adds the manual step; listed in scope and files)
- A command outside backticks can trip the wording guard → fixed (the rule says "any command in backticks"; criterion 1's example uses backticks)
- The example question "Restow the claude package?" named no actor → fixed (the example now names Etienne and asks a question; labels are orders to Claude)
- A restow is a rule 12 permission step, not a manual step → fixed (glossary entry and examples use a login and a 1Password unlock)
- "its exact command" assumes every step has one → fixed (the rule says "any command")
- "Never end a turn in prose" contradicts Codex's plain-text question → fixed (the ban applies to Claude Code only)
- The Proof list checked text only, not behaviour → fixed (a live throwaway-terminal check with `hc get`, recorded as evidence; the hook-output step now cites the existing test)
- The mirrored YAML line exceeds yamllint's 120 characters → fixed (a `>-` folded string)
- The §7a sentence grows past 20 words → fixed (the triggers become sub-bullets)
- Decision 1 used "manual action", the glossary's avoided word → fixed (it says "manual step")
