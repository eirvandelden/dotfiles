# Plan: campaign workers on Sonnet

Author: Claude (plan worker), for Etienne van Delden. Status: accepted (2026-12-23). Type: chore. Delivery: autonomous. Codex: no.

## Problem

In a campaign (the `campaign` skill, PR #340), every repository gets its own plan worker and its own deliver worker, and each one runs on Opus. The own-plans critic also runs on Opus. A campaign across ten repositories therefore spends ten or more Opus sessions, and that uses up much of Etienne's token budget.

## Proposed outcome

Campaign work runs on Sonnet: the plan workers, the own-plans critic and the deliver workers. The code review that runs before the batch merge stays on Opus. Every stage outside a campaign keeps the model it has today.

## Affected users and systems

- Etienne, who pays the token budget of each campaign.
- The campaign coordinator, which starts the workers through `hand-off-plan`.
- `herdr-app/.config/herdr-app/scripts/hand-off-plan.sh`, which picks the model of each stage worker.
- The `reviewer` agent (`claude/.claude/agents/reviewer.md`), which a Sonnet deliver worker can fork.
- The docs that state the models: the campaign skill, the plan skill, `references/autonomous-delivery.md` and the playbook.

## Constraints

- No new dependencies, no system tools, no migrations, no deploy files. No permission under playbook rules 8, 9, 11, 12 or 13 is needed.
- Non-campaign stages keep their models: a non-campaign plan (interactive or `--auto`) stays on Opus, implement stays on Sonnet, every review stays on Opus.
- `hand-off-plan.sh` cannot tell a campaign own-plans worker from a non-campaign autonomous plan today: both run `plan --auto --codex no`. The change gives the script a reliable campaign signal.
- Docs that state models must match the code: the campaign skill, the plan skill (Auto mode step 2, Critique section, `--reference` exception), playbook rule 24 and §7a, `references/autonomous-delivery.md`. `claude/.claude/core-values.yml` mirrors no rule that names a model, so it does not change.
- Existing tests pin models: `test/herdr_app_worker_scripts_test.rb` (`model_of`), `test/autonomy_contract_test.rb` (critic command), `test/campaign_contract_test.rb`. The non-campaign assertions stay as they are.

## In scope

- `hand-off-plan.sh` starts a campaign plan worker on Sonnet: the own-plans worker (new `--campaign` option) and the reference worker (`--reference`, which implies it).
- `hand-off-plan.sh` starts every deliver worker on Sonnet (the deliver stage is campaign-only).
- The campaign plan worker's prompt names the Sonnet critic `claude -p --model sonnet --permission-mode plan` for a plan whose Codex field is no. This also covers a deviating reference plan's own critique.
- The `reviewer` agent pins `model: opus`, so a here-backend review dispatched from a Sonnet deliver worker still runs on Opus.
- The review skill's `here` backend dispatches the `reviewer` agent with the Agent tool, `subagent_type: reviewer` and no `model` parameter, never as a `fork`: a fork or a `model` parameter would override the pin.
- A campaign deliver worker reviews through the review skill's pane backend (`start-review`, `claude --model opus`), never the `here` backend. This holds on a code root too, where agents still load from the stowed `~/.claude/agents/`.
- The campaign skill passes `--campaign` on the own-plans command.
- Doc updates: campaign skill, plan skill (Auto mode step 2, Critique section), review skill (`here` backend dispatch), `references/autonomous-delivery.md` (Campaign worker section), playbook rule 24 and §7a critique bullet.
- Tests for each of the above.

## Out of scope

- The campaign code review model: it stays on Opus (start-review.sh, the review skill's read-only Claude CLI backend and the `reviewer` agent).
- The model of any non-campaign stage: a non-campaign plan and the non-campaign critic stay on Opus, implement stays on Sonnet.
- The coordinator's own critique of a campaign's reference plan: it runs once per campaign, in the coordinator session, through the plan skill's normal critic.
- The fix-CI chore of a reference campaign: it runs under its own slug through the normal plan flow.
- `codex/.codex/agents/reviewer.toml` and `codex/.codex/rules/default.rules`: campaign workers are Claude sessions, and Codex never critiques a `Codex: no` campaign plan.
- `claude/.claude/core-values.yml`: no mirrored rule names a model.
- A cross-check of `--campaign` against the campaign ledger.

## Acceptance criteria

- A campaign coordinator in own-plans mode runs `hand-off-plan plan fix-ci --auto --codex no --campaign`; the plan worker starts as `claude --model sonnet`.
- That worker's prompt tells it to run its critic as `claude -p --model sonnet --permission-mode plan`.
- A campaign coordinator in reference mode runs `hand-off-plan plan fix-ci --reference ~/.agents/campaigns/fix-ci/reference-plan.md`; the worker starts as `claude --model sonnet`, and its prompt names the Sonnet critic for a deviating plan.
- A campaign coordinator runs `hand-off-plan deliver fix-ci`; the deliver worker starts as `claude --model sonnet`.
- Etienne runs `hand-off-plan plan fix-login --auto --codex no` outside a campaign; the worker still starts as `claude --model opus`, and its prompt never names `--model sonnet`.
- An interactive `hand-off-plan plan fix-login` still starts on Opus, and `hand-off-plan implement fix-login` still starts on Sonnet.
- `hand-off-plan plan fix-login --campaign` (no `--auto`), `implement fix-login --auto --campaign` and `deliver fix-ci --campaign` are refused with a message that names `--campaign`, and no worktree or pane is created.
- A campaign deliver worker reviews through `start-review`, which starts the reviewer as `claude --model opus`.
- A Sonnet session that reviews through the review skill's here backend dispatches the `reviewer` agent, and that agent runs on Opus.
- `hand-off-plan plan fix-ci --reference <path> --campaign` and `hand-off-plan plan fix-ci --auto --codex yes --campaign` are accepted and start on Sonnet.
- The campaign skill, the plan skill, `references/autonomous-delivery.md` and the playbook state the same models as the script.

## Decisions

- Campaign plan workers run Sonnet: `hand-off-plan plan <slug> --reference <path>` and the own-plans worker (`plan --auto --codex no` started by a campaign coordinator) — Opus per repository costs too much of the token budget.
- The own-plans critic runs Sonnet (`claude -p --model sonnet --permission-mode plan`) in a campaign — same token-budget reason.
- Campaign deliver workers (`hand-off-plan deliver <slug>`) run Sonnet — same token-budget reason.
- The campaign code review keeps Opus (`claude -p --model opus` in the review skill and the `reviewer` agent) — the last check before the batch merge stays strong.
- Delivery: autonomous without Codex — Etienne's answer on the delivery mode, given in the brainstorm.
- Type: chore — given in the brainstorm.
- Rejected: moving the campaign review to Sonnet — the review is the last check before the batch merge.
- Rejected: changing the model of any non-campaign stage — only campaign spend is the problem.

## Open questions

None.

## Design

### Domain terms

- **Campaign**, **Campaign folder**, **Coordinator**, **Own-plans mode**, **Reference plan**, **Deviation**, **Codex field**: as `GLOSSARY.md` defines them.
- **Campaign worker** (proposed new glossary term): a stage worker that `hand-off-plan` starts for a campaign coordinator — a reference worker (`plan --reference`), an own-plans worker (`plan --auto --campaign`) or a deliver worker (`deliver`). It runs on Sonnet. The phrase already appears in `hand-off-plan.sh` and `autonomous-delivery.md`; it goes into the glossary only once Etienne agrees it.
- No word in the intent sections is on a glossary `Avoid:` list.

### Diagrams

Before: the stage alone picks the model.

```mermaid
classDiagram
  class HandOffPlan["hand-off-plan.sh"] {
    plan: opus
    implement: sonnet
    deliver: opus
  }
  class ReviewerAgent["reviewer agent"] {
    model: inherited from the caller
  }
```

After: the stage and the campaign signal pick the model; the reviewer pins Opus.

```mermaid
sequenceDiagram
  participant C as Campaign coordinator (Opus)
  participant H as hand-off-plan.sh
  participant P as Plan worker (Sonnet)
  participant K as Critic (claude -p --model sonnet)
  participant D as Deliver worker (Sonnet)
  participant R as Reviewer (Opus)
  C ->> H : plan slug --auto --codex no --campaign
  H ->> P : claude --model sonnet, prompt names the Sonnet critic
  P ->> K : critique plan.md
  P -->> C : Plan ready
  C ->> H : deliver slug
  H ->> D : claude --model sonnet
  D ->> R : start-review (claude --model opus), the pane backend only
  D -->> C : Ready
```

| Command | campaign | Model before | Model after |
|---|---|---|---|
| `plan <slug>` | 0 | opus | opus |
| `plan <slug> --auto --codex yes\|no` | 0 | opus | opus |
| `plan <slug> --auto --codex no --campaign` | 1 | (not valid) | sonnet |
| `plan <slug> --reference <path>` | 1 | opus | sonnet |
| `implement <slug> [--auto]` | 0 | sonnet | sonnet |
| `deliver <slug>` | campaign-only | opus | sonnet |

### Signatures

`herdr-app/.config/herdr-app/scripts/hand-off-plan.sh` — hands one stage of a change to a fresh Claude worker in herdr-app.

```
hand-off-plan.sh <stage> <change-slug> [--auto] [--codex yes|no] [--brainstorm <file>] [--reference <path>] [--campaign]
```

- Parsing: `campaign=0`; the case arm `--campaign) campaign=1 ;;`. The `usage` text lists `[--campaign]` and ends "The only options are --auto, --codex, --brainstorm, --reference and --campaign."
- The `--reference` block sets `campaign=1` next to `auto=1`.
- The `deliver` arm of the stage `case` sets `model="sonnet"`, with the comment that deliver is a campaign worker.
- After the stage `case`: `if [ "$campaign" = 1 ]; then model="sonnet"; fi`.
- Validation, after the slug checks and before any worktree exists: `--campaign` with a stage other than `plan`, or without `--auto`, exits 1 with "--campaign is valid only with plan --auto: deliver and --reference are campaign workers already." `--reference --campaign` passes (redundant). `--campaign --codex yes` passes; its critic is then Codex.
- Prompt: for `stage=plan` and `campaign=1`, `campaign_instruction` becomes " This is campaign work and you run on Sonnet. When the Codex field is no, run the plan skill's fresh Claude critic as claude -p --model sonnet --permission-mode plan, never --model opus." It comes after `role_instruction`, which still says "run the critic the plan skill's Auto mode names"; the plan skill's Auto mode keys the Sonnet critic on the literal phrase "This is campaign work" in the starting prompt, so both instructions name the same critic. The deliver branch of `campaign_instruction` is unchanged.
- The header comment documents `--campaign`, the Sonnet campaign workers and the Opus review.

`claude/.claude/agents/reviewer.md` — report-only reviewer of the branch. Its frontmatter gains `model: opus` after `tools:`. Claude Code takes a named agent's model from its frontmatter unless the Agent call passes a `model` parameter or uses `subagent_type: fork`, which inherits the caller's model.

`agents/.agents/skills/review/SKILL.md` — the `here` backend says: dispatch with the Agent tool, `subagent_type: reviewer`, with no `model` parameter, never a `fork`. The description and the backend list say "dispatched in-session" instead of "forked in-session".

`agents/.agents/bin/hand-off-plan` passes `"$@"` through unchanged; it needs no change.

Not checked: a bash script and Markdown change; no Ruby signature changes, so `steep check` has nothing to check.

### Complexity

No database and no query. Each hand-off makes the same external calls as before (one `herdr-app-pane open`, the existing reference and brainstorm checks). The new path is one variable and three constant-time `if` checks.

### Invariants

1. A plan worker started with `--campaign` or `--reference` runs `claude --model sonnet`. Enforced by the override after the stage `case`.
2. A plan without `--campaign` and without `--reference` runs `claude --model opus`, whatever `--auto` and `--codex` say. Enforced by the plan arm, which only `campaign=1` overrides.
3. A deliver worker runs `claude --model sonnet`. Enforced by the deliver arm.
4. Implement always runs Sonnet. Unchanged.
5. `--campaign` is refused outside `plan --auto`, before any worktree or pane exists. Enforced by the validation guard.
6. A campaign plan prompt names `claude -p --model sonnet --permission-mode plan`; a non-campaign prompt never names `--model sonnet`. Enforced by the plan branch of `campaign_instruction`.
7. Every Claude review round of a campaign runs on Opus. The pane backend is enforced by its command line (`start-review.sh`, `claude --model opus`, unchanged), and the Campaign worker section makes it the deliver worker's only backend. The read-only CLI backend is enforced by its command line (`claude -p --model opus`, unchanged). The `here` backend, outside a campaign, is enforced by the `reviewer.md` frontmatter pin together with the dispatch rule (no `model` parameter, never a `fork`).
8. The docs and the script state the same models. Enforced by the contract tests.

### Alternatives

- **Chosen: an explicit `--campaign` option**, which the campaign skill passes on the own-plans command; `--reference` and `deliver` are campaign workers by definition. The call site shows the model choice, the test needs no fixture beyond the existing harness, and nothing leaks into nested stages. Cost: a coordinator that forgets the option spends Opus tokens; that is never wrong behaviour, and a contract test pins the option in the campaign skill.
- **Rejected: read the campaign ledger.** `hand-off-plan.sh` would call `Campaign::Ledger.campaign_branch?(origin, slug)` for every `plan --auto`. Nothing to forget, but the model choice depends on a file away from the call site, needs the ledger to exist before the hand-off (an order only prose guarantees), adds a Ruby process per hand-off and needs a fake ledger and a GitHub-shaped origin path in the tests.
- **Rejected: an environment variable the coordinator exports** (for example `HERDR_APP_CAMPAIGN`). Every nested stage, every later hand-off from the coordinator's shell and a herdr-app core started from it would inherit the variable, so a non-campaign plan could run on Sonnet.
- **Review: a doc rule plus a pin, not one alone.** A rule that tells the deliver worker to use the pane backend is a request, not a guarantee; a frontmatter pin alone is overridden by a `fork` or a `model` parameter, and does not reach a code root before stow. The plan uses both: the Campaign worker section names the pane backend, and the `reviewer.md` pin with the dispatch rule covers every other here-backend review.

## Design decisions

- The deliver stage switches to Sonnet by its own arm, not through the `campaign` variable, because it is campaign-only today. A future non-campaign deliver stage must revisit that line; the header comment says so.
- A deviating reference plan runs its own critique on Sonnet too: it is per-repository campaign work, and the brainstorm's reason (token spend per repository) applies. The `--reference` prompt carries the same critic line.
- The coordinator's one critique of the reference plan keeps the plan skill's normal critic (Opus). The Decisions name only the own-plans critic, and this critique runs once per campaign, not per repository.
- `model: opus` in `reviewer.md` applies to every here-backend review, not only campaign reviews. Outside a campaign this changes nothing in practice: the sessions that fork it (an interactive Opus session, an Opus autonomous coordinator) already run on Opus. See Flagged concerns.
- A campaign deliver worker uses only the pane backend for review. It runs in herdr-app, so the pane backend is its default already; the rule closes the code-root gap, where the worker reads skills from the code root but agents from the stowed `~/.claude/agents/`, so an unstowed `reviewer.md` pin would not reach it.
- `--campaign --codex yes` is allowed rather than refused: the campaign skill always passes `--codex no`, and an extra refusal adds a rule with no user.

## Flagged concerns

- The brainstorm rejects changing the model of any non-campaign stage. The `reviewer.md` pin is global, so a here-backend review dispatched from a Sonnet session outside a campaign would move from Sonnet to Opus. Chosen side: the pin, because the agreed Decision says the campaign review keeps Opus whatever backend runs it, and no non-campaign stage forks the reviewer from Sonnet today (implement never reviews; the review stage runs on Opus).

## Integration points

- The campaign coordinator's own-plans command in `agents/.agents/skills/campaign/SKILL.md`.
- `herdr-app-pane open`, which receives `claude --model <model>` as its argv (unchanged interface).
- The code-root form `env HERDR_APP_CODE_ROOT=… claude --setting-sources project,local --settings … --model <model>` (unchanged; it takes the same `model`).
- Claude Code's agent frontmatter `model:` field and the Agent tool's `model` parameter and `fork` type, which override it.

## Files that change

- `herdr-app/.config/herdr-app/scripts/hand-off-plan.sh` — the `--campaign` option, its validation, the Sonnet override, the deliver model, the campaign plan critic line, the header comment and usage text.
- `claude/.claude/agents/reviewer.md` — `model: opus` in the frontmatter.
- `agents/.agents/skills/campaign/SKILL.md` — the own-plans command gains `--campaign`; one line: campaign plan and deliver workers run on Sonnet (`--reference` and `deliver` imply it, own-plans passes `--campaign`), the campaign review stays on Opus.
- `agents/.agents/skills/plan/SKILL.md` — Auto mode step 2 and the Critique section: "When the starting prompt says 'This is campaign work', the fresh Claude critic is `claude -p --model sonnet --permission-mode plan`." The `--reference` exception's "runs its own critique as above" then covers the deviating plan.
- `agents/.agents/skills/review/SKILL.md` — the `here` backend dispatch rule (Agent tool, `subagent_type: reviewer`, no `model` parameter, never a `fork`); "forked in-session" becomes "dispatched in-session" in the description and the backend list.
- `agents/.agents/skills/plan/references/autonomous-delivery.md` — Campaign worker section: the worker runs on Sonnet; it reviews only through the review skill's pane backend (`start-review`, `claude --model opus`), never the `here` backend, so the review stays on Opus on a code root too.
- `agents/.agents/PLAYBOOK.md` — rule 24: campaign plan and deliver workers run on Sonnet, the campaign review stays on Opus. §7a critique bullet: in a campaign plan the fresh Claude runs `--model sonnet`. The existing Opus strings the tests assert stay.
- `test/herdr_app_worker_scripts_test.rb` — new tests and one changed assertion (see Proof).
- `test/campaign_contract_test.rb` — new contract tests (see Proof).
- `test/autonomy_contract_test.rb` — one new contract test (see Proof).

## Order of work

1. Write `test_a_campaign_plan_worker_runs_on_sonnet_with_a_sonnet_critic` in `test/herdr_app_worker_scripts_test.rb`, run it, watch it fail (the script refuses `--campaign`).
2. Add the `--campaign` option, the Sonnet override and the plan critic line to `hand-off-plan.sh`. Run the test green.
3. Add `test_an_autonomous_plan_outside_a_campaign_keeps_opus` (green on arrival: it pins unchanged behaviour). Add `test_plan_reference_runs_on_sonnet`, watch it fail, set `campaign=1` in the `--reference` block. Add `test_campaign_outside_plan_auto_is_refused`, watch it fail, add the validation guard. Add `test_campaign_combines_with_reference_and_codex_yes`; it must pass against the guard.
4. Change the deliver assertion in `test_deliver_opens_a_new_row_without_a_change_space` to `sonnet`, and add `assert_equal("sonnet", model_of(herdr_app_only_opening))` to `test_code_root_passes_env_setting_sources_and_settings`; watch both fail, switch the deliver arm to Sonnet.
5. Add `test_the_campaign_review_stays_on_opus`, watch it fail, add `model: opus` to `reviewer.md`, the dispatch rule to the review skill and the pane-backend rule to the Campaign worker section.
6. Add the doc contract tests (`test_own_plans_workers_pass_the_campaign_option`, `test_the_docs_put_campaign_workers_on_sonnet`, `test_a_campaign_plan_runs_a_sonnet_critic`), watch them fail, update the campaign skill, the plan skill and the playbook.
7. Update the header comment and usage text of `hand-off-plan.sh`.
8. Run `bin/test`, then the linters (`lefthook run pre-commit --all-files` or each of rubocop, shellcheck, yamllint, markdownlint on the touched files).
9. Run the manual check for the reviewer pin (see Proof).

## Risks

- A coordinator that forgets `--campaign` runs that worker on Opus: token cost only. The contract test on the campaign skill guards the documented command.
- If Claude Code ignored the agent frontmatter `model:`, a here-backend review from a Sonnet session would run on Sonnet. The manual check in Proof catches that. A campaign deliver worker uses only the pane backend (`start-review`, `claude --model opus`), so a campaign review stays Opus regardless.
- On a code root, agents load from the stowed `~/.claude/agents/`, not from the code root, so the `reviewer.md` pin reaches a code-root run only after stow. The pane-backend rule covers campaign reviews meanwhile.
- Sonnet plans and critiques may be weaker than Opus ones. Accepted by Decision: the Opus review before the batch merge stays the strong check, and Etienne still accepts own plans himself.
- Rejected: reading the ledger and an environment variable (see Alternatives).

## Proof

- Own-plans worker starts on Sonnet → `test/herdr_app_worker_scripts_test.rb` `test_a_campaign_plan_worker_runs_on_sonnet_with_a_sonnet_critic`
- Own-plans worker's prompt names the Sonnet critic → `test/herdr_app_worker_scripts_test.rb` `test_a_campaign_plan_worker_runs_on_sonnet_with_a_sonnet_critic`
- Reference worker starts on Sonnet and names the Sonnet critic → `test/herdr_app_worker_scripts_test.rb` `test_plan_reference_runs_on_sonnet`
- Deliver worker starts on Sonnet → `test/herdr_app_worker_scripts_test.rb` `test_deliver_opens_a_new_row_without_a_change_space` (assertion changed to `sonnet`)
- Non-campaign autonomous plan stays on Opus without a Sonnet critic → `test/herdr_app_worker_scripts_test.rb` `test_an_autonomous_plan_outside_a_campaign_keeps_opus`
- Interactive plan stays on Opus, implement on Sonnet → `test/herdr_app_worker_scripts_test.rb` `test_plan_opens_in_plan_mode` and `test_plan_opens_the_change_space_and_implement_splits_into_it_with_their_models` (unchanged)
- `--campaign` outside `plan --auto` is refused with no worktree or pane → `test/herdr_app_worker_scripts_test.rb` `test_campaign_outside_plan_auto_is_refused`
- A campaign deliver worker reviews through `start-review` on Opus → `test/campaign_contract_test.rb` `test_the_campaign_review_stays_on_opus` (the Campaign worker section names the pane backend and forbids `here`), plus the existing `test/herdr_app_worker_scripts_test.rb` `test_opens_claude_model_opus_in_the_row`
- The reviewer agent runs on Opus when a Sonnet session dispatches it → `test/campaign_contract_test.rb` `test_the_campaign_review_stays_on_opus`, and check: copy the worktree's `claude/.claude/agents/reviewer.md` into `<scratch>/.claude/agents/reviewer.md` (a project agent overrides the stowed user agent of the same name), then from `<scratch>` run `claude --model sonnet -p --output-format stream-json --verbose "Use the Agent tool with subagent_type reviewer and no model parameter, with the prompt 'Reply OK, then stop.'"`, and confirm the subagent's assistant messages carry an Opus `model` field.
- `--reference --campaign` and `--auto --codex yes --campaign` are accepted on Sonnet → `test/herdr_app_worker_scripts_test.rb` `test_campaign_combines_with_reference_and_codex_yes`
- A code-root deliver worker starts on Sonnet → `test/herdr_app_worker_scripts_test.rb` `test_code_root_passes_env_setting_sources_and_settings` (new `sonnet` assertion)
- The docs state the same models as the script → `test/campaign_contract_test.rb` `test_own_plans_workers_pass_the_campaign_option`, `test_the_docs_put_campaign_workers_on_sonnet`; `test/autonomy_contract_test.rb` `test_a_campaign_plan_runs_a_sonnet_critic`
- Invariant: a plan without `--campaign` or `--reference` runs Opus, enforced by the plan arm of the stage `case` → `test/herdr_app_worker_scripts_test.rb` `test_an_autonomous_plan_outside_a_campaign_keeps_opus`
- Invariant: `--campaign` is refused before any worktree exists, enforced by the validation guard → `test/herdr_app_worker_scripts_test.rb` `test_campaign_outside_plan_auto_is_refused`
- Invariant: every Claude review round of a campaign runs on Opus, enforced by `start-review.sh`, the Campaign worker pane-backend rule, the review skill's CLI backend, and the `reviewer.md` pin with the dispatch rule → `test/campaign_contract_test.rb` `test_the_campaign_review_stays_on_opus`, plus the existing `test_opens_claude_model_opus_in_the_row`

Per changed file, the unit tests expected, named as behaviour:
- `herdr-app/.config/herdr-app/scripts/hand-off-plan.sh`: `test_a_campaign_plan_worker_runs_on_sonnet_with_a_sonnet_critic` (also asserts the prompt holds "This is campaign work"), `test_an_autonomous_plan_outside_a_campaign_keeps_opus`, `test_plan_reference_runs_on_sonnet`, `test_campaign_outside_plan_auto_is_refused`, `test_campaign_combines_with_reference_and_codex_yes`, `test_deliver_opens_a_new_row_without_a_change_space`, `test_code_root_passes_env_setting_sources_and_settings`.
- `claude/.claude/agents/reviewer.md`, `agents/.agents/skills/review/SKILL.md`, `autonomous-delivery.md`: `test_the_campaign_review_stays_on_opus` (parses the frontmatter YAML: `model == "opus"`; asserts `start-review.sh` holds `claude --model opus`, the review skill holds `claude -p --model opus --permission-mode plan` and its `here` backend holds `subagent_type: reviewer`, "no `model` parameter" and "never a `fork`", and the Campaign worker section names `start-review` and forbids the `here` backend).
- `agents/.agents/skills/campaign/SKILL.md`: `test_own_plans_workers_pass_the_campaign_option` (holds `hand-off-plan plan <slug> --auto --codex no --campaign`).
- `agents/.agents/PLAYBOOK.md`, `agents/.agents/skills/plan/references/autonomous-delivery.md`: `test_the_docs_put_campaign_workers_on_sonnet` (rule 24 and the Campaign worker section name Sonnet for campaign workers and Opus for the review).
- `agents/.agents/skills/plan/SKILL.md`, `agents/.agents/PLAYBOOK.md`: `test_a_campaign_plan_runs_a_sonnet_critic` (Auto mode, Critique and the §7a critique bullet each hold `claude -p --model sonnet --permission-mode plan`; Auto mode and Critique also hold "This is campaign work"). The existing `--model opus` assertions stay unchanged.

Test setup: the existing `HerdrAppHarness` stubs for herdr-app and hc, the `WITH_ORIGIN` git fixture and the `campaign_reference` helper; contract tests read the files directly. No new fixtures.

---
Domain skills applied: software-design, glossary, diagrams, dotfiles-maintenance.

## Critique

### Round 1 (claude -p --model opus)

- The manual check of the reviewer pin runs in the worktree, where `~/.claude/agents/reviewer.md` is the unpinned stowed copy from main, and it trusts the model to name itself → fixed (the check copies `reviewer.md` into `<scratch>/.claude/agents/`, runs from there with `--output-format stream-json --verbose`, and reads the subagent's `model` field)
- Invariant 7 claims more than the pin enforces: a `fork` or an Agent `model` parameter overrides the frontmatter, and the review skill calls its `here` backend "a fork" → fixed (the review skill's `here` backend now dispatches with `subagent_type: reviewer`, no `model` parameter, never a `fork`; the contract test pins that wording; Invariant 7 names what enforces each backend)
- A code-root campaign does not get the pin, because agents load from the stowed `~/.claude/agents/`, not the code root → fixed (the Campaign worker section makes the pane backend the deliver worker's only review backend; Risks and Design decisions name the gap)
- `--reference --campaign`, `--campaign --codex yes` and the code-root Sonnet launch have no test → fixed (new `test_campaign_combines_with_reference_and_codex_yes`; a `sonnet` assertion in `test_code_root_passes_env_setting_sources_and_settings`)
- The prompt holds two critic instructions with no named marker for the plan skill's condition → fixed (the plan skill keys the Sonnet critic on the literal phrase "This is campaign work"; both the script test and the contract test assert it)
- Step 3's `--reference` test is green the moment it is written, because step 2 already sets the override → fixed (step 3 now adds `campaign=1` in the `--reference` block after that test fails, and marks the unchanged-behaviour test as green on arrival)
