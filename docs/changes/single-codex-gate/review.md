# Review: single-codex-gate

## Round 1 — 2026-12-07T15:27Z — ac6c9f4f (codex)

`codex review --base origin/main`: no actionable regressions found. Codex ran the focused tests and linters (passed); its full-suite run was interrupted by sandbox cache failures and one timeout that passed in isolation. The coordinator's own `bin/test` run is green (129 files, 0 failed).

No findings.

## Round 2 — 2026-12-07T15:32Z — ac6c9f4f (claude)

- [ ] Important: The plan skill's `## Critique` role still says it is "Meant for a second model: `codex exec -m gpt-6.1-sol …` reviewing a Claude-written plan", with no Codex-field condition. `plan.md` lists "Critique role" under Files that change and puts "Every text that names the critic … follows the one field" in scope, but this section is unchanged. A worker that reads this role on a `Codex: no` plan gets told to use Codex as the critic. — `agents/.agents/skills/plan/SKILL.md:300` → fixed (Critique role names the critic by the Codex field; test_the_critique_role_names_the_critic_by_the_codex_field, in Fix review findings for the Codex gate)
- [ ] Important: The rewritten `test_plan_delivery_mode_offers_three_options_and_no_codex_review_question` drops the old `assert_match(/only .*autonomous/i, delivery)`. The rule it pinned still holds in the text ("the answer applies only to autonomous delivery, so step-by-step plans carry no such field", `SKILL.md:96`), but no test pins it now. This weakens an existing test. — `test/autonomy_contract_test.rb:223` → fixed (assertion restored in test_plan_delivery_mode_offers_three_options_and_no_codex_review_question, in Fix review findings for the Codex gate)
- [ ] Nit: With the slug forgotten, `hand-off-plan.sh plan --auto --codex yes` reads `--auto` as the slug, then refuses with "--codex is valid only with plan --auto.", which contradicts what the caller typed. The `--codex` checks run before the slug-looks-like-an-option check, so that clearer message never shows. The same applies to `herdr-app/.config/herdr-app/scripts/hand-off-plan.sh:109`. — `herdr/.config/herdr/scripts/hand-off-plan.sh:106` → fixed (slug checks run before the --codex checks in both scripts; test_a_forgotten_slug_with_codex_names_the_slug in both worker tests, in Fix review findings for the Codex gate)
- [ ] Nit: The autonomous-delivery reference still names the pane path as `hand-off-plan plan --auto`, without the now-required `--codex yes|no`. — `agents/.agents/skills/plan/references/autonomous-delivery.md:5` → fixed (reference names hand-off-plan plan <slug> --auto --codex yes|no; test_the_delivery_reference_hands_off_the_plan_with_the_codex_option, in Fix review findings for the Codex gate)
- [ ] Nit: No contract test pins the `--needs codex only when the Codex field is yes` instruction for a Claude coordinator's preflight. `test_codex_gates_name_the_codex_field_not_one_spelling` checks only for the words "Codex field" in this file, so the coordinator's preflight gate can be lost from the text without a test failing. — `agents/.agents/skills/plan/references/autonomous-delivery.md:11` → fixed (test_the_coordinator_passes_needs_codex_only_on_codex_yes, in Fix review findings for the Codex gate)

## Round 3 — 2026-12-07T15:52Z — 784e6979 (codex)

`codex review --base origin/main` on the fixes: no actionable regressions found; the seven affected test files passed.

No findings.

## Round 4 — 2026-12-07T16:09Z — 784e6979 (claude)

Round 2 fixes verified in 784e6979: the Critique role names its critic by the Codex field; the `only .*autonomous` assertion is back; both hand-off scripts check the slug before `--codex`; the delivery reference names `--auto --codex yes|no`; a contract test pins `--needs codex only when the Codex field is yes`. Compliance: all five acceptance criteria and every `## Proof` test exist in the diff; no existing test was weakened, skipped or deleted. Touched test files (7) are green; rubocop, shellcheck `-S warning` and `no-hardwrap` are clean.

- [ ] Nit: The rewritten Delivery mode question still says "you" three times ("you accept the plan", "you approve the merge"). Playbook rule 27 forbids "you" in an agent question, and `question-wording-guard.rb` denies such an `AskUserQuestion`. Name Etienne instead. — `agents/.agents/skills/plan/SKILL.md:94` → fixed (the question names Etienne; rule-27 assertion added, in Name Etienne in the delivery question and fix the metadata comment)
- [ ] Nit: The module comment still ends "Conflicting values refuse.", but conflicting Codex values do not refuse: `codex?` reads them as no. Limit the sentence to Status and Delivery, as the plan skill's header-fields paragraph does. — `agents/.agents/skills/plan/scripts/plan_metadata.rb:6` → fixed (comment says conflicting Codex values read as no, in Name Etienne in the delivery question and fix the metadata comment)

## Round 5 — 2026-12-08T09:33Z — e3cdb3fa (codex)

`codex review --base origin/main` on the Round 4 fixes: no actionable regressions found; the seven targeted test files and the Ruby, shell and Markdown linters pass.

No findings.

## Round 6 — 2026-12-08T09:42Z — e3cdb3fa (claude)

Round 4 fixes verified in e3cdb3fa: Delivery mode item 2 names Etienne and holds no "you", pinned by the rule-27 assertion in `test_plan_delivery_mode_offers_three_options_and_no_codex_review_question`; the `PlanMetadata` comment limits refusal to Status and Delivery and says conflicting Codex values read as no. `Review#open_findings` reads every closure in Rounds 2 and 4 as closed. Whole-branch diff against main, all three passes: no stale `Codex review: yes`, "other model family" or "cross-model" text is left in the skills, playbook or hand-off scripts; `check_codex`, `codex?` and `run_preflight` match `### Signatures` with inline RBS; no Law of Demeter chain or glossary `Avoid:` word in added lines. Compliance: all five acceptance criteria and every `## Proof` test exist; no existing test was weakened, skipped or deleted. The seven touched test files are green (102 runs, 0 failures); rubocop, shellcheck `-S warning` and `no-hardwrap` are clean.

No findings.
