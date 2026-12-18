# Plan: Compact PR bodies on work repositories

Author: Claude. Status: accepted (2026-12-18). Type: feature. Delivery: autonomous. Codex: no.

## Problem

On a work repository, the PR body that `deliver` opens is too long for a coworker to read. A recent body ran to about 4000 characters: Summary, Why, Implementation Details bullets, Deliberate choices, Domain terms, two Mermaid diagrams, Stakeholders and 5 test checkboxes. The reviewer said it was no longer human readable and that the diagrams add nothing for coworkers. `fill-pr-template` wrote part of it (Problem, Proposed outcome, Domain terms, Diagrams). An agent wrote the rest by hand.

## Proposed outcome

On a work repository, each heading of the PR body holds 1–3 sentences. The body has no Domain terms, no Diagrams, no implementation bullets, no "deliberate choices" list and at most 3 test steps. The Problem appears once. A work ADR still gets its full source material from the local `plan.md`. Personal repositories keep the full body, byte for byte.

## Affected users and systems

- Coworkers who review PRs on work repositories.
- `fill-pr-template` (called by `deliver`), the `deliver` skill text, the `finish` skill's work ADR step, the `plan` skill's one-line PR-body note.
- Agents that edit a PR body by hand on a work repository.

## Constraints

- Never name the employer or a work repository in this public repository.
- Say "change scope", never "work scope" (glossary).
- No hard length cap and no refusal in `deliver`.
- Personal repositories: the PR body stays exactly as today.
- No new dependency, system tool, migration or deploy file: no permission needed (playbook rules 8, 9, 11, 12, 13).
- The sibling change compact-work-docs writes the general compact-writing rule for work. This change writes only the PR-specific rule and links to the general one.

## In scope

- `fill-pr-template` asks `ChangeScope` for the change scope itself.
- On work: no `## Design` subsection reaches the body.
- On work: when the template has a Why heading that takes the Problem, the Summary holds only the Proposed outcome.
- `deliver` SKILL "PR body": a short-body rule for work, for the parts an agent writes by hand.
- `finish` SKILL work ADR step: read the local `docs/changes/<slug>/plan.md` in the change's worktree (`<main>/.worktrees/<slug>/docs/changes/<slug>/plan.md` when finish runs from the main checkout; the slug is the branch name): Problem, Proposed outcome, Design diagrams, Alternatives, Risks. Without it, fall back to the PR body, which on work holds no diagrams; the paragraph says so for both branches.
- `finish` SKILL section 3 (work): restate the short-body rule by reference to deliver's "PR body", where `after-push` and reviewer requests run, so an agent that edits the body there sees it.
- `plan` SKILL line 15: say the work body holds no Design subsection.
- Tests for all of the above.

## Out of scope

- Mechanical trimming of sentences or paragraphs.
- Any change to personal PR bodies.
- Any change in `dotfiles-work`.
- The general compact-writing rule for other work documents (compact-work-docs).
- The handover sections (autonomous delivery is personal only).

## Acceptance criteria

- A work plan with a Domain terms subsection and a Mermaid diagram gives a PR body with neither.
- A work repository template with Summary and Why headings gets the Problem under Why only; the Summary holds the Proposed outcome.
- A work repository template with a Summary heading and no Why heading gets Problem and Proposed outcome under Summary.
- A work plan with no template gives a body with a Summary part and no Implementation part.
- A personal repository, or a directory without a known origin, gives the same body as before this change.
- `deliver` on a work repository opens a draft PR whose body holds no diagram from the plan.
- The `deliver` skill tells an agent that writes a work PR body by hand: 1–3 sentences per heading, no diagrams, no domain terms, no implementation bullets, no deliberate-choices list, at most 3 test steps.
- The `finish` skill's work section points an agent that edits the PR body to the deliver short-body rule.
- The `finish` skill's work ADR step reads the local `plan.md`, diagrams included, and falls back to the PR body when it is absent.

## Flagged concerns

- Work ADRs keep the plan's diagrams, while the sibling compact-work-docs records that diagrams add nothing for coworkers in work-facing text. Side chosen: ADRs are an exception; this plan's report asks compact-work-docs to list ADRs as one.

## Decisions

- Split from compact-work-docs; both plans run at the same time — keeps each PR small (brainstorm).
- On work, each heading gets 1–3 sentences; no Domain terms, Diagrams, implementation bullets or deliberate-choices list; test steps capped at 3 — matches the reviewer's complaint (brainstorm).
- fill-pr-template drops the Design subsections on work; deliver's skill text gets a short-body rule; no hard cap, no refusal — a cap would block deliver for little gain (brainstorm).
- The rule lives in the public dotfiles, keyed on the change scope; nothing changes in dotfiles-work — the scope check and tests live here, and the rule needs no employer name (brainstorm).
- Personal repositories keep the current full body (brainstorm).
- fill-pr-template calls ChangeScope itself, not a flag from deliver — it must give the right body when run alone.
- The work ADR step reads the local plan.md, not the compact PR body — no reason given.
- Work ADRs keep the plan's diagrams; ADRs are an exception to "no diagrams for coworkers" — an ADR is a long-lived reference, so a diagram earns its place there, unlike a review body.
- No mechanical trimming; the agent shortens the Summary by hand — plans vary in shape, so a rule would cut badly.
- On work, drop the Problem from the Summary when a Why heading takes it — no text appears twice, with no judgement call.
- The deliver skill holds the PR-specific rule and links to compact-work-docs' general rule; whichever plan lands second adds the link — neither plan blocks the other.
- Autonomous delivery without Codex; Type: feature — Etienne's choice at the delivery-mode question.
- Design A: two template walks in `filled_body`, `fill_template` returns its filled categories — agreed at the design gate; smallest diff, and the nesting rules stay in one walk.
- Guard against agents ignoring the short rule: finish's work section points to it too — Etienne named this the riskiest part at the interrogation.
- On work, Implementation Details and headings no category matches keep their template text; an agent fills them by hand under the deliver rule — agreed with design A.

## Open questions

None.

## Design

### Domain terms

- **Change scope** (glossary) — `personal` or `work`; `fill-pr-template` now asks `ChangeScope.work?` itself.
- **Work repository** (glossary) — a repository whose change scope is `work`.
- **Fill** (script-local) — the text per category (`:summary`, `:why`, `:implementation`, `:test`) that `fill_template` puts under matching headings.
- **Why heading** (script-local, not a glossary term) — a template heading in the `:why` category that `fill_template` fills; a choice list or a Why sub-heading absorbed under a filled Summary heading is not one.
- New glossary term, proposed: **PR template** — the repository's own pull request template file that `deliver` finds (`.github/PULL_REQUEST_TEMPLATE.md` and the other `TEMPLATES` paths). Avoid: template (alone), which the glossary already reserves elsewhere.

### Diagrams

```mermaid
sequenceDiagram
  participant Main as fill-pr-template main
  participant Scope as ChangeScope
  participant Body as filled_body
  participant Fill as fill_template
  Main ->> Scope : work?
  Main ->> Body : filled_body(template, plan, work:)
  alt personal or unknown origin
    Body ->> Fill : filler(plan) as today
  else work repository
    Body ->> Fill : filler(plan, work: true) merged with Summary = Proposed outcome
    Fill -->> Body : body, filled categories
    opt :why not filled
      Body ->> Fill : filler(plan, work: true) as is, Summary = Problem + outcome
    end
  end
  Body -->> Main : body, then handover sections as today
```

### Signatures

`fill-pr-template` — fills a PR template from `plan.md`; on a work repository it leaves out the Design subsections and never repeats the Problem.

```ruby
require_relative "change_scope"

# The fill per category. Summary is always Problem + Proposed outcome. On work, no Design
# subsection: implementation is "".
#: (String plan, ?work: bool) -> Hash[Symbol, String]
def filler(plan, work: false)

# The filled template and the categories it filled. Same walk as today; it now also returns the list.
#: (String template, Hash[Symbol, String] fill) -> [String, Array[Symbol]]
def fill_template(template, fill)

# The body for the change scope. On work the first walk uses
# fill.merge(summary: section_body(plan, "Proposed outcome") || "") and is kept only when a Why
# heading was filled; otherwise the second walk uses the plain fill (Problem + Proposed outcome).
# A handover's Verification section, when given, fills the test heading.
#: (String template, String plan, work: bool, ?verification: String?) -> String
def filled_body(template, plan, work:, verification: nil)
```

Main: `puts(joined(filled_body(template, plan, work: ChangeScope.work?, verification: verification), *handover_sections_or_empty))`, with the handover read as today.

Not checked: the dotfiles repository has no Steep setup.

### Complexity

One `git remote get-url origin` process and at most one read of the allowlist file per run, the cost `deliver` already pays. Personal: one template walk, as today. Work: one or two template walks, each linear in the template lines. No database.

### Invariants

- A personal origin, an unknown origin or no git repository gives the same output as before, byte for byte. Enforced by `work: false` taking today's path. Proved by a golden test written before the change and by the existing suite run outside any git repository.
- On work, no text from `## Design` reaches the body. Enforced in `filler` (`implementation: ""`); the existing empty checks then neither fill nor append Implementation.
- On work, the Problem never appears twice. Enforced in `filled_body`: the outcome-only Summary stays only when `fill_template` reports `:why` filled.
- On work, the Problem is never lost. A Why heading that is a choice list, or a Why sub-heading absorbed under a filled Summary, is not reported as filled, so the second walk puts Problem + outcome in the Summary.
- Edge: on work with a filled Why heading and an empty Proposed outcome, the Summary heading keeps its template text; the Problem still appears once.

### Alternatives

- **A. Two walks in a top-level `filled_body`, `fill_template` returns its filled categories (chosen).** Small diff; the absorption rules stay in the one walk; personal path unchanged. Cost: work may walk the template twice.
- **B. A `PullRequestBody` class that owns the fill, the two walks and the handover.** Deep, but it moves about 30 lines into a class and loses their blame history, and tests still go through the CLI because the script runs main at load. Rejected: larger than the behaviour change.
- **C. A frozen `BODY_PROFILES` table per change scope (`Data.define`).** Makes a third rule a data edit, but replaces `DESIGN_SUBSECTIONS_IN_BODY`, repeats identical fields in both rows and adds a profile type for two differences. Rejected: indirection with no third rule in sight.
- Rejected by all three: predicting the Why heading from the heading list before the walk. It would drop the Problem for a Why sub-heading absorbed under Summary, or copy the walk's rules.

## Design decisions

- The work path is tested by running the script inside a git repository with a work origin and a temporary `HOME` that lists it, as `delivery_harness.rb`'s `allow_work_remote` does. `run_fill` gains `origin: nil` (a URL): each call runs in its own fresh subdirectory of `@dir`, with the allowlist written into the temporary `HOME` every time. `nil` means no git repository, a personal URL means personal, `WORK_URL` means work. The existing tests no longer depend on the origin of the checkout that runs them.
- When `plan.md` is absent at the work ADR step, the ADR falls back to the PR body, as today; the skill text states that this body holds no diagrams.

## Integration points

- `deliver` calls `fill-pr-template` unchanged; the script now reads the origin of the current directory, which is the change's worktree.
- `ChangeScope` (`agents/.agents/skills/finish/scripts/change_scope.rb`) and `RemoteMatcher` (`claude/.claude/hooks/remote_matcher.rb`), unchanged.
- The private `after-push` hook and any agent that edits a work PR body by hand: they follow the new deliver SKILL rule.

## Files that change

- `agents/.agents/skills/finish/scripts/fill-pr-template` — `require_relative "change_scope"`; `filler(plan, work:)`; `fill_template` also returns its filled categories; new `filled_body`; main asks `ChangeScope.work?`; header comment states the work rule.
- `test/fill_pr_template_test.rb` — a golden test of today's personal output, added first; `run_fill(origin:)` runs with `chdir: @dir`, a temporary `HOME`, `GIT_DIR` and `GIT_WORK_TREE` unset, and for work a `git init` with a work origin; new work tests.
- `test/deliver_test.rb` — a new fixture: `plan_text` plus a `## Design` with `### Domain terms`, `### Diagrams` (a Mermaid fence) and `### Signatures`; `work_change(plan:, template:)`; one work test with that plan and a Summary + Why template.
- `agents/.agents/skills/deliver/SKILL.md` — "PR body": the work rule for `fill-pr-template` and for bodies written by hand; a link to compact-work-docs' general rule if that has merged.
- `agents/.agents/skills/finish/SKILL.md` — section 3: one line pointing an agent that edits the PR body to deliver's "PR body" rule; ADR step: read the local `plan.md` on work, diagrams included; fall back to the PR body.
- `agents/.agents/skills/plan/SKILL.md` — line 15: on a work repository the body holds no Design subsection.
- `test/pull_request_flow_test.rb` — contract assertions for the deliver and finish wording.
- `GLOSSARY.md` — **PR template**, on acceptance.

## Order of work

1. Write the acceptance test in `test/deliver_test.rb` (work plan with a Design → body without a Mermaid fence, without Domain terms, Problem once), run it, watch it fail.
2. Add the golden personal test to `test/fill_pr_template_test.rb` and run it green against today's script. Inputs: `PLAN_WITH_DESIGN`, a template with Summary, Why, Implementation and Testing headings, and `HANDOVER`. The expected body is a literal heredoc captured from today's script, never computed at run time.
3. Give `run_fill` the `origin:` option and the hermetic environment; add the work tests; watch them fail.
4. Change `fill-pr-template`: `require_relative`, `filler(work:)`, `fill_template` return value, `filled_body`, main, header comment.
5. Run `bin/test test/fill_pr_template_test.rb` and `bin/test test/deliver_test.rb`: all green, the golden test unchanged.
6. Add the contract assertions in `test/pull_request_flow_test.rb`; watch them fail.
7. Edit the deliver, finish and plan SKILL texts; the contract tests go green. The deliver edit keeps step 3's "Fill the PR body" wording and the `fill-pr-template` mention in "## Auto mode", which `test/autonomy_contract_test.rb` pins; run `bin/test test/autonomy_contract_test.rb` right after this step.
8. Run `bin/test` and the lefthook linters (rubocop, markdownlint no-hardwrap) on every touched file.

## Risks

- `require_relative` from the stowed link: `require_relative` resolves the real file path, and `change_scope.rb` already relies on that for its deep `remote_matcher` path; `deliver` and `change-scope` require it the same way. The tests run the source path, not the link.
- A Why sub-heading absorbed under Summary could lose the Problem; the two-walk design and a dedicated test pin it.
- The existing fill tests ran in the checkout's own origin; running them in a temporary directory could hide a behaviour that depended on it. The golden test, written first, catches any byte change.
- Rejected: a hard length cap (would block deliver); mechanical trimming (plans vary in shape).

## Proof

- A work plan with Domain terms and a diagram gives a body with neither → `test/deliver_test.rb` `test_on_a_work_repository_the_body_holds_no_design_subsection`
- deliver on work opens a draft PR without diagrams → `test/deliver_test.rb` `test_on_a_work_repository_the_body_holds_no_design_subsection`
- Work template with Summary and Why: Problem under Why only, Summary holds the outcome → `test/fill_pr_template_test.rb` `test_on_work_a_why_heading_takes_the_problem_out_of_the_summary`
- Work template with Summary and no Why: Problem and outcome under Summary → `test/fill_pr_template_test.rb` `test_on_work_without_a_why_heading_the_summary_keeps_problem_and_outcome`
- Work plan with no template: Summary, no Implementation → `test/fill_pr_template_test.rb` `test_on_work_without_a_template_no_implementation_part_is_appended`
- Personal or unknown origin: body unchanged → `test/fill_pr_template_test.rb` `test_a_personal_body_matches_the_golden_output`, `test_a_personal_origin_and_no_origin_give_the_same_body`, and every existing test
- The deliver skill states the hand-written work rule → `test/pull_request_flow_test.rb` `test_deliver_states_the_short_work_pr_body_rule`
- The finish work section points to the short-body rule → `test/pull_request_flow_test.rb` `test_finish_work_section_points_to_the_short_body_rule`
- The finish work ADR step reads the local plan.md in the change's worktree with diagrams, and falls back to the PR body without diagrams → `test/pull_request_flow_test.rb` `test_the_work_adr_step_reads_the_local_plan`
- Invariant: no Design text on work, enforced in `filler` → `test/fill_pr_template_test.rb` `test_on_work_no_design_subsection_reaches_the_body`
- Invariant: on work the Problem never appears twice and is never lost, enforced in `filled_body` → `test/fill_pr_template_test.rb` `test_on_work_a_why_sub_heading_absorbed_under_summary_keeps_the_problem_in_the_summary`, `test_on_work_a_choice_list_why_heading_keeps_the_problem_in_the_summary`

Per changed file, the unit tests expected:
- `fill-pr-template`: the `test_on_work_*` tests, the two personal tests above, and every existing test unchanged.
- `deliver` (unchanged code): the one work integration test.

Test setup: `run_fill(origin: WORK_URL)` runs `git init` in a fresh subdirectory of `@dir`, adds origin `git@github.com:employer/their-app.git`, and passes a temporary `HOME` whose `.claude/consent-guard-allowed-remotes.txt` lists `employer/their-app` (as `DeliveryHarness#allow_work_remote`), with `IsolatedGit` loaded and `GIT_DIR`/`GIT_WORK_TREE` unset. `deliver_test.rb` reuses `work_change`, which gains `plan:` and `template:`, with the new Design fixture and a Summary + Why template, so "Problem once" and "no Domain terms" are not vacuous.
---
Domain skills applied: software-design, glossary, diagrams, ruby-style.

## Critique

### Round 1 (claude)

- `run_fill(work:)` cannot express a personal origin, and a second call in one `@dir` sees the first call's origin → fixed (`run_fill` takes an `origin:` URL; each call gets a fresh subdirectory and the allowlist every time)
- The `filler` signature cannot return two different Summaries as the diagram implied → fixed (`filler` keeps Problem + outcome; `filled_body` merges the outcome-only Summary for the first walk; diagram and Signatures updated)
- The work ADR step does not say where `plan.md` is when finish runs from the main checkout → fixed (In scope names `<main>/.worktrees/<slug>/docs/changes/<slug>/plan.md`; slug from the branch; contract test asserts it)
- The fallback ADR text would still promise diagrams the work body no longer holds → fixed (the paragraph covers both branches; the fallback states the body holds no diagrams)
- The deliver acceptance test had no fixture that proves "no Domain terms" and "Problem once" → fixed (new Design fixture with Domain terms, Diagrams and Signatures; `work_change` gains `template:` with a Summary + Why template)
- The golden test's inputs were not specified → fixed (`PLAN_WITH_DESIGN`, Summary/Why/Implementation/Testing template, `HANDOVER`; literal heredoc expected body)
- The `require_relative` risk claimed test coverage the tests do not give → fixed (Risks line now gives the real-path reason and says the tests run the source path)
- The deliver wording could break `test/autonomy_contract_test.rb` → fixed (Order of work step 7 keeps the pinned wording and runs that test right after)
