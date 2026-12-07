# Plan: One Codex gate for autonomous delivery

Author: Etienne van Delden de la Haije. Status: accepted (2026-12-07). Type: bugfix. Delivery: autonomous. Codex review: yes.

## Problem

In autonomous delivery Etienne cannot keep Codex out of a change. The plan interview asks "Also review with Codex?", but that answer gates only the code review. The plan critique always runs Codex (`plan/SKILL.md` Auto mode step 2, PLAYBOOK §7a, both `hand-off-plan.sh`), and `delivery-preflight` always runs `codex login status`. On 2026-12-07 (terminal-font-rendering) Etienne answered "Claude only", then saw the Codex plan critique run.

A second defect sits in the header parser: `PlanMetadata.header` stops at a field it does not know, and `SEPARATOR` does not split before one. A `Codex:` line written before `Delivery: autonomous` therefore hides the delivery mode, and `commit-plan` commits an accepted autonomous plan without checking its critique.

## Proposed outcome

One answer, given once in the plan interview, decides all Codex use in an autonomous delivery. Yes: Codex critiques the plan and reviews the code, and the preflight checks the Codex login. No: Codex never runs and never asks Etienne anything; a fresh Claude critiques the plan and Claude alone reviews the code. The critique gate stays in both cases. A `Codex` field anywhere in the header never hides another field.

## Affected users and systems

- Etienne, in every personal autonomous delivery.
- The `plan` skill (Delivery mode, header fields, template, Interactive autonomous plan, Auto mode, Critique, Codex), `references/autonomous-delivery.md`, the `review` and `code-review` skills, PLAYBOOK rule 17 and §7a, both `hand-off-plan.sh`.
- Scripts: `plan_metadata.rb`, `delivery-preflight`, `start-delivery`. `commit-plan` changes behaviour only through `PlanMetadata`.
- The memory note `feedback-say-autonomous-needs-codex-critique.md` (outside the repository).

## Constraints

- No permissions under playbook rules 8, 9, 11, 12 or 13 are needed: no dependency, system tool, migration or deploy file.
- In-flight plans carry `Codex review: yes|no`; they keep parsing with the same meaning.
- The Codex critique command stays `codex exec -m gpt-6.1-sol -c model_reasoning_effort=medium` (memory `feedback-codex-critique-model`).
- `core-values.yml` line 8 names no critic, so it stays as it is; PLAYBOOK rule 17 changes only its wording ("a critique").

## In scope

- Rename the header field to `Codex: yes|no`; `Codex review:` stays readable as the same value; a missing field means no.
- Fold the Codex choice into Delivery mode step 2 as three options: step-by-step, autonomous with Codex, autonomous without Codex. Step 3 goes away.
- On `Codex: no` or a missing field, the critique of a Claude author runs with `claude -p --model opus --permission-mode plan`.
- `delivery-preflight` checks the Codex login only with `--needs codex`; `start-delivery` and the coordinator pass it only on `Codex: yes`.
- Every text that names the critic or the Codex review follows the one field.
- The header parser knows `Codex` and `Codex review` from one field list.
- The plan skill defines the Codex field once (alias and conflict rule); every prose gate names "the Codex field" and points to that definition.
- `hand-off-plan.sh plan --auto`, in herdr and herdr-app, takes a required `--codex yes|no`; the worker prompt carries the value.
- The plan skill's Interrogate step offers a second-model critique only for step-by-step plans; an autonomous plan follows its Codex field.
- Update the memory note's framing after acceptance.

## Out of scope

- Step-by-step delivery: it runs no critique and carries no Codex field.
- A Codex author's critic: it stays Claude.
- Codex use outside autonomous delivery (a manual `codex` session, the `critique` role on request).
- The critique format and `PlanCritique` closure rules.
- Guards that refuse a `(codex)` round after the fact (rejected design, see Alternatives).

## Acceptance criteria

- Etienne picks "autonomous without Codex": the plan gets `Codex: no`, a fresh Claude critiques it, the preflight reports Codex as n/a without starting `codex`, and the review runs Claude only.
- Etienne picks "autonomous with Codex": the plan gets `Codex: yes`, Codex critiques it, the preflight checks the Codex login, and Codex plus Claude review the code.
- An in-flight plan with `Codex review: yes` behaves as `Codex: yes`; one with `Codex review: no` or no field behaves as `Codex: no`.
- A plan header with `Codex: no` on its own line before `Delivery: autonomous` still reads as autonomous, and `commit-plan` refuses it without a closed critique.
- A header `Status: accepted. Codex: no. Delivery: autonomous.` reads as accepted and autonomous.

## Decisions

- One up-front question gates all Codex use in the autonomous flow — Etienne wants no Codex surprises; an approval covers the whole process.
- A yes covers both the plan critique and the code review; no separate review question — "that is when I approve the usage of codex in the entire process".
- A no means Codex is never run and never asks Etienne anything: not in the plan critique, the review, the hand-off, or start-delivery — Etienne's words.
- When Codex is declined, the plan critique runs with a fresh Claude (`claude -p --model opus --permission-mode plan`) — keeps the critique gate with no Codex call.
- Skipping the critique when Codex is declined is rejected — loses the independent check.
- Rename the field to `Codex: yes|no` and keep reading `Codex review:` — the name matches its new scope; old plans keep parsing.
- Type: bugfix — the critique ran Codex after Etienne declined it.
- Fold the Codex choice into the delivery question as three options — one answer settles delivery and Codex, fewer turns.
- Deliver this change autonomous with Codex critique and Codex review — Etienne's choice for this change.
- Design: the text gate plus the preflight gate, no round guards — it closes every place Codex runs today with no after-the-fact refusals.
- The riskiest part is in-flight plans — every old header form gets a test and keeps its meaning.

## Open questions

None.

## Design

### Domain terms

- **Codex field**: the header field `Codex: yes|no`, written only for autonomous delivery. One answer covers the plan critique, the preflight's Codex check and the code review. `Codex review: yes|no` is the legacy name of the same field. A missing field, or values that disagree, mean no.
- **Critic**: the CLI that writes a `### Round <n> (<critic>)` under `## Critique`. A Claude author uses `codex exec -m gpt-6.1-sol …` on `Codex: yes` and `claude -p --model opus --permission-mode plan` otherwise. A Codex author always uses `claude -p --model opus --permission-mode plan`.
- Existing terms unchanged: critique, round, enabled reviewer, preflight, coordinator. "Codex field" is a candidate glossary term.

### Diagrams

```mermaid
stateDiagram-v2
    [*] --> DeliveryMode : interview step 2
    DeliveryMode --> StepByStep : step-by-step, no Codex field
    DeliveryMode --> AutoCodex : autonomous with Codex, Codex yes
    DeliveryMode --> AutoClaude : autonomous without Codex, Codex no
    AutoCodex --> Critique : codex exec
    AutoClaude --> Critique : claude -p
    Critique --> Preflight : accepted
    Preflight --> Review : --needs codex only on yes
    Review --> [*] : Claude always, Codex round only on yes
```

```mermaid
classDiagram
  class PlanMetadata {
    NAMES
    +accepted?(text) bool
    +autonomous?(text) bool
    +codex?(text) bool
  }
  class start_delivery
  class delivery_preflight {
    NEEDS database browser codex
  }
  class commit_plan
  start_delivery --> PlanMetadata : codex?
  start_delivery --> delivery_preflight : --needs codex on yes
  commit_plan --> PlanMetadata : accepted? autonomous?
```

### Signatures

`PlanMetadata` reads the metadata paragraph of a `plan.md`.

```ruby
NAMES = "Author|Status|Type|Delivery|Codex review|Codex"  # one field list; FIELD, SEPARATOR and header build on it

#: (String text) -> bool
def codex?(text)  # the values of "Codex" and "Codex review" together, deduplicated, == ["yes"]
```

`accepted?`, `autonomous?`, `header` and `fields` keep their signatures; `header`'s take_while uses `NAMES`.

`delivery-preflight`: `NEEDS = %w[database browser codex]`.

```ruby
#: (bool needed) -> [String, String]
def check_codex(needed)  # ["n/a", "the plan records no Codex"] unless needed; never runs codex then
```

`start-delivery`:

```ruby
#: (String text) -> void
def run_preflight(text)  # system(path, *(PlanMetadata.codex?(text) ? ["--needs", "codex"] : []))
```

Checked by: steep check

### Complexity

One more alternative in a per-line header regex; `codex?` is one pass over the header lines. On no, the preflight starts one process fewer. No new processes on yes.

### Invariants

- A `Codex:` or `Codex review:` field, on its own line or inline, never ends the header or swallows another field. Enforced by `PlanMetadata::NAMES`.
- `codex?` is true only when every Codex value is `yes`; missing or disagreeing values fail closed to no. Enforced by `PlanMetadata.codex?`.
- The preflight starts `codex` only with `--needs codex`. Enforced by `delivery-preflight`; `start-delivery` passes it only when `codex?`.
- On no, no instruction starts Codex for the critique or the review. Text contract in plan Auto mode, review Auto mode, PLAYBOOK §7a, both hand-off prompts; pinned by contract tests.

### Alternatives

- **Text gate plus preflight gate (chosen).** Closes every place that starts Codex today with a small diff.
- **Enforced gate with round guards.** Adds refusals in `PlanCritique` and `commit-review` for a `(codex)` round on a no-Codex plan. Rejected: the guards act only after Codex already ran, they add coupling, and Etienne prefers simple designs.
- **Text-only gate.** Parser regex fix and text only. Rejected: the preflight still runs `codex login status` on no, which breaks "Codex never runs".

## Design decisions

- Disagreeing `Codex:` and `Codex review:` values fail closed to no instead of refusing acceptance. Failing closed already prevents an unwanted Codex run; a refusal adds a stop with no gain.
- The `--auto` plan worker starts before `plan.md` exists, and the herdr TUI script takes no `--brainstorm`. So `hand-off-plan.sh plan --auto` takes a required `--codex yes|no` in both tools; it refuses without one, so an approved yes is never lost. The worker prompt says "Record `Codex: <value>` in the header and run the critic the plan skill's Auto mode names for it." `--codex` is refused outside `plan --auto`.
- Prose gates do not call `PlanMetadata`. The plan skill's header-fields paragraph is the one definition of the Codex field: `Codex:` or the legacy `Codex review:`, yes only when every value is yes, missing or disagreeing means no. The review, code-review, autonomous-delivery and PLAYBOOK texts say "the Codex field is yes (plan skill, header fields)" instead of quoting one spelling.
- The Interrogate step's "offer a second-model critique" applies to step-by-step plans only. An autonomous plan already has its critic from the Codex field, and the interview never asks about Codex again.

## Integration points

- The installed skills under `~/.claude/skills` and `~/.agents` are stow links to the main checkout, so the new behaviour applies after merge.
- `hand-off-plan.sh` in herdr and herdr-app; `start-delivery` from a Codex session.

## Files that change

- `agents/.agents/skills/plan/scripts/plan_metadata.rb` — `NAMES` list, `Codex` field, `codex?`.
- `agents/.agents/skills/plan/scripts/delivery-preflight` — `codex` in `NEEDS`; Codex check is n/a unless needed; usage line.
- `agents/.agents/skills/plan/scripts/start-delivery` — passes `--needs codex` only on `codex?`.
- `agents/.agents/skills/plan/SKILL.md` — header list (line 15), Delivery mode with three options and no step 3, field text (lines 97, 99, 247), Interactive autonomous plan ("the critic Auto mode step 2 names"), Auto mode step 2 critic choice, Critique role, Codex section.
- `agents/.agents/skills/plan/references/autonomous-delivery.md` — `Codex: yes` wording; preflight gets `--needs codex` on yes; Codex is critic and second reviewer only on yes.
- `agents/.agents/skills/review/SKILL.md` — Auto mode, CLI backend and Codex section say `Codex: yes`.
- `agents/.agents/skills/code-review/SKILL.md` — Codex section says `Codex: yes`.
- `agents/.agents/PLAYBOOK.md` — rule 17 "a critique"; §7a lines on Codex critic, critique command per field, independent review.
- `herdr/.config/herdr/scripts/hand-off-plan.sh`, `herdr-app/.config/herdr-app/scripts/hand-off-plan.sh` — required `--codex yes|no` for `plan --auto`, refused elsewhere; auto plan `role_instruction` records `Codex: <value>` and runs the critic the plan skill's Auto mode names for it; usage lines.
- `agents/.agents/skills/plan/SKILL.md` also — header-fields paragraph defines the Codex field once; Interrogate limits the second-model critique offer to step-by-step; Pane hand-off text names `--codex`.
- Tests listed under Proof.

## Order of work

1. Write the regression tests in `test/plan_metadata_test.rb` and `test/commit_plan_test.rb`, run them, watch them fail.
2. Fix `plan_metadata.rb` (`NAMES`, `codex?`); run those tests green.
3. Write the preflight and start-delivery regression tests; watch them fail; change `delivery-preflight` and `start-delivery`; green.
4. Write the contract tests for plan, playbook, review, code-review and both hand-off scripts; watch them fail; rewrite the text; green.
5. Update the existing contract tests that pin `Codex review: yes` and "Also review with Codex?".
6. Run `bin/test`, rubocop, shellcheck, markdownlint (`no-hardwrap`).
7. After acceptance, outside the repository: rewrite the memory note `feedback-say-autonomous-needs-codex-critique.md` to the one-gate framing.

## Risks

- In-flight plans: an old `Codex review:` header must keep its meaning; the existing `test_reads_codex_review_inline_and_fields_on_their_own_lines` stays unchanged and new tests cover each old form.
- A missed Codex mention in prose reintroduces the always-Codex critique; contract tests refute "other model family" in the hand-off prompts.
- A coordinator with `Codex: yes` that forgets `--needs codex` finds a missing Codex login only at the review.
- A caller of `hand-off-plan.sh plan --auto` without `--codex` is now refused; no such caller exists in the repository today.

## Proof

- Autonomous without Codex: Claude critic → `test/autonomy_contract_test.rb` `test_plan_auto_mode_runs_a_fresh_claude_critique_without_codex`
- Autonomous without Codex: preflight never starts codex → `test/delivery_preflight_test.rb` `test_codex_is_not_applicable_without_needs`
- Autonomous without Codex: start-delivery passes no Codex need → `test/start_delivery_test.rb` `test_passes_needs_codex_to_the_preflight_only_on_codex_yes`
- Autonomous with Codex: Codex critic and Codex review → `test/autonomy_contract_test.rb` `test_playbook_gates_the_codex_critique_on_the_codex_field`, `test_review_auto_mode_runs_codex_first_when_the_plan_opts_in` (updated)
- One question, three options → `test/autonomy_contract_test.rb` `test_plan_delivery_mode_offers_three_options_and_no_codex_review_question`
- In-flight plans keep their meaning → `test/plan_metadata_test.rb` `test_codex_reads_codex_and_legacy_codex_review_yes`, `test_codex_is_false_when_missing_no_or_conflicting`, `test_reads_codex_review_inline_and_fields_on_their_own_lines` (unchanged)
- A `Codex:` line before Delivery stays autonomous → `test/plan_metadata_test.rb` `test_a_codex_line_does_not_hide_a_later_delivery_field`; `test/commit_plan_test.rb` `test_refuses_an_autonomous_plan_whose_codex_line_precedes_delivery_without_a_critique`
- Inline `Codex:` reads as accepted and autonomous → `test/plan_metadata_test.rb` `test_an_inline_codex_field_does_not_swallow_delivery`
- Hand-off prompts take the critic from the Codex field → `test/herdr_worker_scripts_test.rb`, `test/herdr_app_worker_scripts_test.rb` `test_an_auto_plan_worker_takes_its_critic_from_the_codex_field`
- An approved Codex choice reaches the auto plan worker → `test/herdr_worker_scripts_test.rb`, `test/herdr_app_worker_scripts_test.rb` `test_an_auto_plan_worker_records_the_codex_value`, `test_plan_auto_without_codex_is_refused`, `test_codex_outside_plan_auto_is_refused`
- Prose gates share one definition with the alias and conflict rule → `test/autonomy_contract_test.rb` `test_plan_header_fields_define_the_codex_field_with_alias_and_conflict_rule`, `test_codex_gates_name_the_codex_field_not_one_spelling`
- The interview never asks about Codex again for an autonomous plan → `test/autonomy_contract_test.rb` `test_interrogate_offers_a_second_model_critique_only_for_step_by_step`
- Invariant: the preflight starts codex only with `--needs codex`, enforced by `delivery-preflight` → `test/delivery_preflight_test.rb` `test_codex_is_not_applicable_without_needs`

Per changed file, the unit tests expected:
- `plan_metadata.rb`: `PlanMetadata.codex?` reads yes from either name; false when missing, no or conflicting; header keeps fields after a `Codex` line.
- `delivery-preflight`: Codex n/a without `--needs codex`; `missing` when not logged in with it (`test_codex_that_is_not_logged_in_is_missing` passes `--needs codex`).
- `start-delivery`: preflight stub receives `--needs codex` only on yes.

Test setup: existing temp-repo helpers in each test file; the preflight test's `codex` stub logs calls; start-delivery's preflight stub logs its arguments.

---
Domain skills applied: software-design, glossary, diagrams, ruby-style.

## Critique

### Round 1 (codex)

- The automatic plan worker cannot always receive the Codex choice: the herdr TUI script rejects `--brainstorm`, so an approved yes has no transport and can become no → fixed (both `hand-off-plan.sh` take a required `--codex yes|no` for `plan --auto`, refused elsewhere; worker-script tests added for both tools)
- Prose gates renamed to `Codex: yes` do not carry the legacy alias or the conflict rule, which live only in `PlanMetadata.codex?` → fixed (the plan skill's header-fields paragraph defines the Codex field once with alias and conflict rule; every prose gate names the Codex field and points there; contract tests added)
- The Interrogate step still offers a second-model critique for every non-trivial plan, which can reopen the Codex choice → fixed (the offer applies to step-by-step plans only; contract test added)
