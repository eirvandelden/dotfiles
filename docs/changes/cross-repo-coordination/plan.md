# Plan: cross-repo-coordination

Author: Etienne van Delden de la Haije. Status: accepted (2026-12-19). Type: feature. Delivery: autonomous. Codex: no.

## Problem

Etienne cannot drive one change across many personal repositories from one place. On 2026-12-18 about 20 "release-on-merge" sessions ran at once, 11 of them waiting on him, with no single view of their state. Several repositories had a red `main`, which blocked or confused the per-repository work. Each repository needed its own "accepted" and its own `/finish`, and sessions asked the same question one repository at a time.

## Proposed outcome

- `fleet-status` prints one table line per personal repository under `~/Developer`: `main` CI state, open PRs, worktrees, change folders, live agent sessions. `fleet-status --campaign <slug>` prints only that campaign's repositories and adds the ledger status, the reason and a waiting-on-Etienne mark.
- A `campaign` skill runs one coordinator per cross-repo change in its own herdr-app space. It discovers personal repositories, Etienne confirms the set, it adopts the sessions he confirms, and drives each repository through autonomous delivery with at most 10 repositories in progress. A campaign has one of two modes. With a reference plan, the reference gets one critique and one "accepted". In own-plans mode, for changes whose cause differs per repository such as a red `main`, each repository gets its own plan and critique, and Etienne accepts the closed plans in batches.
- A repository with a red `main` gets its own fix-CI chore first; its ledger entry waits for that fix.
- Workers send questions to the coordinator. Etienne gets one question for questions with the same meaning across repositories; every asking worker gets the answer.
- Ready campaign PRs merge in batches: Etienne ticks them in one `AskUserQuestion`, and only the ticked heads merge.

## Affected users and systems

- Etienne, the one approver.
- The Claude campaign coordinator and its per-repository workers (herdr-app terminals through `hand-off-plan`). A Codex coordinator is a fallback that never merges: Etienne runs `$finish` per repository.
- Every personal repository under `~/Developer` (origin owner `eirvandelden` or `eirvandelden-dev`).
- Dotfiles: new `campaign` skill and `fleet-status`; changed `plan` scripts, `hand-off-plan.sh`, `deliver` script, `finish/scripts/ship`, `consent-guard.rb`, PLAYBOOK rule 17 and §7a, `core-values.yml`, `plan`/`finish`/`deliver` skill prose, `SKILLS-INDEX.md`, `GLOSSARY.md`.

## Constraints

- Playbook rule 25: a red CI is fixed first in its own worktree and PR; in-progress work rebases on top.
- Rules 6, 8, 9, 11, 12, 13 stay in force in every repository. A campaign's reference plan lists every rule-8/9/11/12/13 permission it needs; the one "accepted" approves only those.
- Personal repositories only (`RemoteMatcher.personal?`).
- A gate change edits PLAYBOOK.md and `core-values.yml` together (`dotfiles-maintenance` skill). The wording keeps "never merge" and "`/finish` is the merge approval", and adds "or Etienne's ticked selection in a campaign", so `core_values_test.rb`, `autonomy_contract_test.rb` and `delivery_contract_test.rb` keep their meaning.
- No new dependencies: Ruby stdlib, `git`, `gh` (`gh pr merge --match-head-commit` exists, checked with `gh pr merge --help`), `hc`.
- Approved permissions for this delivery: none needed (no gems, system tools, migrations or deploy files in dotfiles).
- The acceptance run uses this worktree's code, never the stowed copies, and never stows: the coordinator starts with a generated settings file whose hook paths point at the worktree, and every worker gets worktree script and skill paths.
- A repository plan is committed into repositories that may be public: it never holds an absolute home path.

## In scope

- `fleet-status`, both modes.
- `campaign` skill: discovery with confirmation, session adoption with confirmation, reference and own-plans modes, ledger, worker limit, question merging, fix-CI preflight, per-repository workers through `hand-off-plan`, batch plan acceptance in own-plans mode, batch merge, resume from the campaign folder, launch on a given code root.
- `Campaign::Ledger` Ruby object and its `campaign-ledger` command.
- The reference link from a repository `plan.md` to an accepted reference plan, checked by `commit-plan` and `deliver`.
- `hand-off-plan.sh plan <slug> --reference <path>`: a worker that writes and commits the repository plan and reports `Plan committed:`.
- `hand-off-plan.sh deliver <slug>`: a worker that delivers one repository with a committed autonomous plan, stops after `ship --no-merge` and reports `Ready:`.
- The merge gate: `MergeApproval` in `consent-guard.rb`, `ship --approved-head`, and `ship` refusing a plain merge of a campaign branch.
- `HERDR_APP_CODE_ROOT`: a code root that the campaign launcher and `hand-off-plan.sh` use for hooks, scripts and skills.
- PLAYBOOK rule 17 and §7a, `core-values.yml`, `plan`, `finish` and `deliver` skill text, `autonomous-delivery.md`, `SKILLS-INDEX.md`, glossary terms.
- The end-to-end acceptance run: an own-plans campaign that fixes the red `main` of Etienne's personal repositories, on this worktree's code, before `deliver`.

## Out of scope

- Work repositories: a campaign and `fleet-status` skip every non-personal repository.
- The vendored `speed-run` skill stays unchanged.
- A `Workflow`-script fan-out.
- Signed approvals (HMAC journal, Keychain, new approval hooks).
- Merges without Etienne's selection: agents still never merge on their own.
- Batch merges from a Codex coordinator.
- `start-delivery`: no campaign flow uses it, so it does not change.
- A real release-on-merge campaign: it runs after the merge, from main. The reference-plan mode gets fixture proof only in this delivery.

## Acceptance criteria

- `fleet-status` with 3 personal and 2 work repositories under `~/Developer` prints 3 lines; the one whose `main` has one failed workflow and a newer green one shows `red`.
- `fleet-status` while `gh` fails for one repository prints `?` in that line's CI and PR cells, one warning line, and the other lines in full.
- `fleet-status` lists only a terminal whose agent process still runs, under the main checkout of the worktree it works in.
- `fleet-status --campaign release-on-merge` prints only the campaign's repositories, each with its ledger status and reason, and marks the ones waiting on Etienne.
- Starting a campaign lists every personal repository that matches the filter; nothing starts until Etienne confirms the list.
- A campaign started while 4 sessions already run in its repositories lists those 4; the 3 Etienne confirms become `adopted` ledger entries and each gets one message that names the coordinator; the fourth is left alone.
- With 14 confirmed repositories, 2 of them adopted, and the default limit, at most 10 entries hold a worker; the other 4 stay `queued` and start as slots free.
- Etienne types "accepted" once on the reference plan; each worker then commits its repository plan, which repeats the reference body and adds `## Repository facts`, without a second "accepted".
- A repository plan whose body differs from the reference body, such as a different workflow design, is refused by `commit-plan` until it has its own closed critique and Etienne's own "accepted"; its entry waits in `awaiting_acceptance`.
- A repository plan that links to a reference plan edited after its acceptance is refused by `commit-plan` and by `deliver`.
- In own-plans mode, 5 workers finish closed plans; Etienne sees them together and types "accepted"; the coordinator marks those 5 accepted, commits them and starts their delivery. "accepted fizzy-mcp" accepts only that one.
- In own-plans mode, a plan whose critique is still open is never shown for acceptance.
- In a reference campaign, a repository with a red `main` gets a fix-CI chore plan first; its ledger entry stays `fixing_ci` until that fix merges, then returns to the status it had, rebases and continues.
- 6 workers ask about the tag prefix in 6 different wordings; Etienne sees one question naming the 6 repositories, and all 6 get his answer.
- Etienne ticks 5 of 7 ready PRs in the merge question; the coordinator merges and retires those 5; the other 2 stay open.
- A PR whose head moved after Etienne ticked it does not merge: `ship` stops before marking it ready, and the coordinator asks again for it.
- `ship --approved-head <sha>` is refused when the head appears only in a worker's `hc send` report, in `!` command output, in a compaction summary, in the question text or in "Other" text — anywhere but a ticked option.
- Plain `ship` and `gh pr merge` on a campaign branch are refused; `/finish` outside a campaign works as before.
- A Codex campaign coordinator never merges; it tells Etienne to run `$finish` in each ready worktree.
- The fix-CI campaign runs end to end on this worktree's code: discovery filtered on a red `main`, Etienne confirms, plans accepted in batches, PRs ticked and merged; it leaves every confirmed repository green and merged, or `dropped`/`blocked_ci` with a stated reason. Delivery needs at least one of those merges; the rest may finish after it (see Decisions).

## Decisions

- The goal is a reusable setup to get one change done across many personal repositories; release-on-merge is only the motivating example — Etienne: "help me configure a setup to get changes done over multiple repositories".
- Build a fixed agent or skill to coordinate changes over personal repositories — no reason given beyond the pain in Problem.
- Build both the campaign coordinator and the status view in this one plan — no reason given.
- The status view offers both modes: every personal repository by default, and a campaign filter — no reason given.
- Package the coordinator as a `campaign` skill that runs in its own herdr-app space — per-repository plans and merges need a long-lived coordinator Etienne can talk to.
- The campaign discovers personal repositories under `~/Developer`, optionally filtered, and Etienne confirms the list — no repository missed, no surprise repository touched.
- One "accepted" on the campaign's reference plan covers each repository plan adapted from it; a repository plan that deviates needs its own "accepted" — removes the main wait while keeping a gate on every deviation.
- The campaign adopts sessions that already run in its repositories — fixes today's pain, not only the next campaign.
- At most 10 live workers per campaign, configurable — no reason given.
- The ledger lives in `~/.agents/campaigns/<slug>/` — follows the speed-run precedent, outside every repository.
- Each repository delivers autonomously; the reference plan gets one critique, a deviating repository plan gets its own — matches the one-acceptance decision.
- A red `main` gets its own fix-CI chore plan per repository, accepted by Etienne and delivered first — different causes need their own plans.
- The status view shows every column and marks a failed `gh` call as `?` with one warning, never aborting — one slow repository never hides the others.
- Merging is in scope: ready campaign PRs merge in a batch on one approval — no reason given.
- Etienne approves a merge batch through `AskUserQuestion` (multi-select of ready PRs) — no reason given.
- The release-on-merge campaign is this plan's end-to-end acceptance run, before delivery — no reason given. Superseded by the fix-CI decision below.
- Deliver this change autonomously without Codex — no reason given.
- The reference plan's Constraints list every rule-8/9/11/12/13 permission; the one "accepted" approves exactly those for every linked repository; anything more is a deviation — same as how §7a records approved permissions today.
- Build the hybrid design: thin gates plus a tested ledger object and a checkable repository-plan body — a prose-only ledger drifts after compaction; signed approvals are out of proportion.
- The batch-merge gate is the riskiest part; the critique tests it hardest — merging is irreversible, a bad plan commit is not.
- The acceptance run uses real repositories on this worktree's code: a generated settings file and worktree paths for every worker — Etienne chose it over a dry run; no reason given.
- The acceptance run is a fix-CI campaign over the personal repositories with a red `main`, replacing the release-on-merge run; release-on-merge runs after the merge — no reason given.
- Campaigns may run without a reference plan ("own plans" mode): each repository worker writes its own autonomous plan with its own critique, and Etienne accepts closed plans in batches ("accepted" for all shown, "accepted <repo>" for one) — no fake reference that every plan deviates from.
- Replace the merge gate's shell parser with one exact command form; any other command on a campaign branch that names `ship` or a merge is refused (2026-12-20, after five review rounds) — each parser fix opened a new leak.
- Deliver after the campaign has merged at least one repository through the ticked batch merge; the other repositories are named as in progress (2026-12-20) — the merge gate gets live proof without waiting days for six repositories.

## Open questions

None.

## Design

### Domain terms

- **Campaign** (new): one change delivered across several personal repositories, from one reference plan or from one plan per repository (own-plans mode); its slug names it and is the branch name in every repository.
- **Campaign folder** (new): `~/.agents/campaigns/<slug>/`, holding `ledger.json`, `questions.jsonl`, `reference-plan.md` (reference mode only) and, for a run on other code, `settings.json`.
- **Own-plans mode** (new): a campaign with no reference plan; each repository plan has its own critique and Etienne's acceptance, given in batches.
- **Ledger entry** (new): one personal repository in a campaign: path, slug, status, paused status, reason, worker terminal, PR number, approved head. Avoid: row (the glossary's **Row** is a change's stage terminals).
- **Reference plan** (new): the campaign's one plan, critiqued once and accepted once. Avoid: master plan, template.
- **Repository plan** (new): a repository's `docs/changes/<slug>/plan.md` whose header names a reference plan, whose body repeats the reference body with one `## Repository facts` section inserted before the copied `## Critique`.
- **Deviation** (new): a repository plan whose `Deviations:` is not `none`, or whose body differs from the reference body apart from `## Repository facts`.
- **Approval token** (new): `<owner>/<repo>#<number>@<sha12>` inside a merge option label `Merge <owner>/<repo>#<number>@<sha12>`.
- **Question key** (new): the short key the coordinator gives a worker question; questions with one key share one answer.
- **Code root** (new): the dotfiles checkout whose hooks, scripts and skills a campaign uses; `HERDR_APP_CODE_ROOT`, `$HOME`-stowed copies when unset.
- Reused unchanged: Coordinator, Personal repository, Agent record, PR head, Retirement, Change folder, Terminal address.

### Diagrams

Before:

```mermaid
classDiagram
  class commit_plan
  class deliver
  class PlanMetadata { +accepted?(text) +autonomous?(text) +codex?(text) }
  class PlanCritique { +problems(text) }
  class ship
  class ConsentGuard { never_allowed_reason() }
  commit_plan --> PlanMetadata
  commit_plan --> PlanCritique
  ship --> gh : pr merge --merge
  ConsentGuard --> gh : refuses pr merge while change folder exists
```

After:

```mermaid
classDiagram
  class PlanMetadata { +reference(text) +inherits?(text) }
  class ReferencePlan { +problems(text, home)$ }
  class Ledger { +create(slug, repos, limit)$ +open(slug)$ +entries() +move(repo, to, terminal, head, reason) +ask(repo, key, text) +answer(key, text) +campaign_branch?(origin, branch)$ }
  class MergeApproval { +reason(command, transcript_path, directory)$ }
  class FleetRepository { +all(root)$ +cells(agents, warnings, entry) }
  commit_plan --> ReferencePlan : when inherits?
  deliver --> ReferencePlan : when inherits?
  ReferencePlan --> PlanMetadata
  ReferencePlan --> PlanCritique : reference critique closed
  campaign_ledger_cli --> Ledger
  fleet_status --> FleetRepository
  fleet_status --> Ledger : --campaign
  FleetRepository --> RemoteMatcher
  FleetRepository --> RecordStore : agent records
  FleetRepository --> ProcessTable : still running
  ConsentGuard --> MergeApproval : ship, gh pr merge
  MergeApproval --> Ledger : campaign_branch?
  ship --> Ledger : campaign_branch?
  ship --> gh : pr merge --merge --match-head-commit
```

```mermaid
stateDiagram-v2
  [*] --> queued
  [*] --> adopted : session already runs
  queued --> planning : worker started
  adopted --> delivering : plan already committed
  adopted --> planning : no plan yet
  planning --> awaiting_acceptance : deviation
  awaiting_acceptance --> delivering : Etienne accepted, plan committed
  planning --> awaiting_acceptance : own plan, critique closed
  planning --> delivering : repository plan committed
  delivering --> ready : green CI, review closed, PR head recorded
  ready --> delivering : head moved or CI red
  ready --> merged : ticked and shipped
  queued --> fixing_ci : main red
  planning --> fixing_ci : main red
  delivering --> fixing_ci : main red
  ready --> fixing_ci : main red
  fixing_ci --> queued : fix merged, paused status
  fixing_ci --> planning : fix merged, paused status
  fixing_ci --> delivering : fix merged, paused status
  fixing_ci --> ready : fix merged, paused status
  fixing_ci --> blocked_ci : fix cannot land
  merged --> [*]
```

Every status except `merged` may also move to `dropped`; `dropped` and `blocked_ci` need a reason.

### Signatures

`PlanMetadata` (`agents/.agents/skills/plan/scripts/plan_metadata.rb`): `NAMES` adds `Reference|Deviations`.

```ruby
# [path, digest] from "Reference: ~/.agents/campaigns/<slug>/reference-plan.md @ <sha256-12>", or nil.
#: (String text) -> [String, String]?
def reference(text)

# True only with a Reference and "Deviations: none"; missing or other values fail closed.
#: (String text) -> bool
def inherits?(text)
```

`ReferencePlan` (new, `agents/.agents/skills/plan/scripts/reference_plan.rb`): proves a repository plan rests on an accepted reference plan.

```ruby
# Empty when the link holds: the path starts with "~/", its File.realpath equals
# File.realpath("<home>/.agents/campaigns") + "/<slug>/reference-plan.md", sha256[0,12] equals
# the digest, the reference is accepted with a closed critique and has no Reference of its own,
# the repository plan is accepted, and its body equals the reference body (both without header)
# once its one "## Repository facts" section is removed; that section sits just before the
# copied, closed "## Critique", which stays the last section.
#: (String text, ?home: String) -> Array[String]
def self.problems(text, home: Dir.home)
```

`commit-plan` and `deliver`: when `PlanMetadata.inherits?(text)`, refuse on `ReferencePlan.problems(text).first`. Every existing check still runs as well: `PlanCritique` passes on the copied closed critique. `deliver` re-runs `ReferencePlan` because `implement` may edit `plan.md` after the commit.

`Campaign::Ledger` (new, `agents/.agents/skills/campaign/scripts/ledger.rb`): keeps one campaign's ledger entries and questions consistent.

```ruby
STATUSES = %i[queued adopted planning awaiting_acceptance delivering ready fixing_ci blocked_ci merged dropped].freeze
HOLDING = %i[adopted planning awaiting_acceptance delivering fixing_ci].freeze # count toward the limit

# Refuses an existing slug or a non-personal repository. mode is :reference or :own_plans.
# fixes_ci: true marks a campaign whose own change fixes CI: its entries never enter fixing_ci.
# Adopted entries may exceed the limit; new dispatches then wait.
#: (String slug, repos: Array[String], mode: Symbol, ?fixes_ci: bool, ?adopted: Hash[String, String], ?limit: Integer, ?root: String) -> Ledger
def self.create(slug, repos:, mode:, fixes_ci: false, adopted: {}, limit: 10, root: default_root)

#: (String slug, ?root: String) -> Ledger
def self.open(slug, root: default_root)

# True when an open campaign holds an entry for this origin and branch.
#: (String origin, String branch, ?root: String) -> bool
def self.campaign_branch?(origin, branch, root: default_root)

#: -> Array[Entry]
def entries

# Refuses a transition outside the table, a new holder beyond the limit, ready without a 40-hex
# head, fixing_ci returning anywhere but its paused status, dropped or blocked_ci without a reason.
#: (String repo, to: Symbol, ?terminal: String?, ?head: String?, ?reason: String?, ?pr: Integer?) -> Entry
def move(repo, to:, terminal: nil, head: nil, reason: nil, pr: nil)

# Adds the repository to the open question with this key, or opens a new one.
#: (String repo, String key, String text) -> Question
def ask(repo, key, text)

# Records the answer; returns the question with every asking repository.
#: (String key, String answer) -> Question
def answer(key, answer)

# Records the plans shown to Etienne in one batch, each with the sha256 of its plan.md and of
# that plan.md with an accepted status, which a retry after a failed push recognises.
#: (Array[String] repos) -> Offer
def offer(repos)

# Accepts the named entries, or every entry of the last offer when names is empty. A name matches
# an entry's owner/repo, or a bare repo name that is unique in the ledger; an ambiguous name is
# refused with its candidates. Refuses an entry outside the last offer or whose plan digest changed.
# For each: writes "Status: accepted (<date>)", runs commit-plan in its worktree, pushes, and moves
# it from awaiting_acceptance to delivering. A refused commit-plan restores the plan, so a retry finds
# the offered digest. A plan that already holds the offered text with an accepted status was committed
# by an earlier accept: a retry only pushes and moves it.
#: (?Array[String] names, ?shell: untyped) -> Array[Entry]
def accept(names = [], shell: Shell.new)
```

`Entry` and `Question` are `Data.define` values. `campaign-ledger` (new, `agents/.agents/skills/campaign/scripts/campaign-ledger`) is a thin CLI: `create | entries | move | ask | answer | offer | accept`, JSON out.

`MergeApproval` (new, `claude/.claude/hooks/merge_approval.rb`), called from `never_allowed_reason` in `consent-guard.rb`.

```ruby
# Works on the raw command text; it parses no shell.
# - Exact forms, the only ones that pass on a campaign branch:
#   "[cd PATH && ]PATH/ship --approved-head <sha40>" and "[cd PATH && ][PATH/]ship --no-merge",
#   with PATH made of [A-Za-z0-9_./~-] only.
# - --approved-head <sha40>: refused unless the transcript holds an AskUserQuestion tool_use whose
#   matching tool_result (by tool_use_id, not is_error) has a structured answer whose ", "-split
#   values include an exact option label "Merge <owner>/<repo>#<n>@<sha[0,12]>" of that question,
#   with owner/repo from origin and n the branch's PR. "Other" text, question text, user messages,
#   hc send reports, ! output and summaries never count.
# - Any other command whose text holds the word "ship", "gh pr merge" or a "gh api" "/merge" call:
#   refused when the start directory or any cd/pushd target is on a campaign branch, and when a
#   cd target cannot be resolved while a campaign ledger exists.
# - "gh pr merge -R <owner>/<repo>" or "repos/<owner>/<repo>/pulls/<n>/merge" in any command:
#   refused while an open ledger entry names <owner>/<repo>.
# - No transcript_path (Codex) or an unreadable transcript: refused.
# I_HAVE_USER_CONSENT=1 does not lift it.
#: (String command, String? transcript_path, ?directory: String) -> String?
def self.reason(command, transcript_path, directory: Dir.pwd)
```

`ship` (`agents/.agents/skills/finish/scripts/ship`):

- `--approved-head SHA` (40 hex only): before `gh pr ready` and the CI wait, compare `headRefOid` with SHA and stop with exit 1 on a mismatch; then `gh pr merge --merge --match-head-commit SHA`.
- `--approved-head` with `--no-merge`: refused.
- Without `--approved-head`, on a campaign branch (`Ledger.campaign_branch?`): refuses to merge. Elsewhere unchanged.

`hand-off-plan.sh` (`herdr-app/.config/herdr-app/scripts/hand-off-plan.sh`):

- `plan <slug> --reference <path>`: implies `--auto`, refuses `--codex` and `--brainstorm`, and skips the `plan --auto` need for `--codex`. It replaces the `--auto` acceptance instruction: the worker copies the reference body and its `Codex:` value, inserts `## Repository facts` before the copied `## Critique`, writes `Status: accepted (<date>)` with `Reference:` and `Deviations: none`, commits with `commit-plan` and pushes. On a deviation it leaves `Status: draft`, writes `Deviations: <reason>` and runs its own critique; the coordinator then offers and accepts it like an own plan. The header comment and the plan skill's Auto mode name this exception.
- Own-plans mode reuses `plan <slug> --auto --codex no` unchanged: the worker drafts, closes its critique and reports with `Status: draft`.
- `deliver <slug>` (new stage): needs a committed, accepted autonomous `plan.md`; the worker runs `autonomous-delivery.md` up to `ship --no-merge`. It never merges. It opens with `--new-row` when the change has no row record or change space.
- Campaign-worker protocol, in the `deliver` prompt and in `autonomous-delivery.md`: a worker with a campaign coordinator never addresses Etienne; an escalation sends `Question: <text>` to `COORDINATOR`, keeps the pane open and waits for an `Answer:` message; step 8 becomes the report.
- Reports keep the existing form `<word> <report path>`, with the word per stage or mode (`Plan committed:`, `Ready:`). The report file holds fixed lines `Repository: <owner>/<repo>`, `PR: <n>`, `Head: <sha40>`.
- With `HERDR_APP_CODE_ROOT` set, the worker starts as `env HERDR_APP_CODE_ROOT=<root> claude --setting-sources project,local --settings <campaign folder>/settings.json`, so the stowed user hooks do not load and nested stages inherit the root. Every script and skill path in its prompt, and in `autonomous-delivery.md` (`${HERDR_APP_CODE_ROOT:-$HOME/...}`), points under the code root.

`fleet-status` (new, `agents/.agents/bin/fleet-status`):

```ruby
# One personal repository under ~/Developer, as one table line.
FleetRepository = Data.define(:path, :name)

# Main checkouts whose origin is RemoteMatcher.personal?.
#: (root: String) -> Array[FleetRepository]
def self.all(root:)

# ci (red when the newest run of any workflow on main failed), prs, worktrees, change folders,
# running "core/terminal" list (records filtered through ProcessTable, cwd mapped to the main
# checkout by git rev-parse --git-common-dir)[, status, reason, waiting]; "?" on a gh failure.
#: (agents: Array[HerdrAppAgents::AgentRecord], warnings: Array[String], ?entry: Campaign::Ledger::Entry?) -> Array[String]
def cells(agents:, warnings:, entry: nil)
```

Prose only (`agents/.agents/skills/campaign/SKILL.md`):

- Launch: from a dotfiles checkout, the skill writes the campaign folder's `settings.json` as a full copy of `claude/.claude/settings.json` with every `$HOME/.claude/hooks/` path replaced by `<code root>/claude/.claude/hooks/`, and starts the coordinator with `HERDR_APP_CODE_ROOT=<code root> claude --setting-sources project,local --settings <file>`. Without a code root it uses the stowed copies and plain `claude`.
- Discovery and confirmation, with an optional filter such as "main is red" read from `fleet-status`; adoption proposed from `fleet-status`'s agents cell, Etienne confirms each session, then one `hc send` each.
- Reference mode: reference plan writing, critique and Etienne's one "accepted"; then `plan --reference` per repository.
- Own-plans mode: `plan --auto --codex no` per repository; the coordinator shows closed plans in batches (Problem, cause, fix, files, critique result per repository) and records the batch with `campaign-ledger offer`. On Etienne's typed "accepted" (all shown) or "accepted <repo>" (one), it runs `campaign-ledger accept`. A word inside an `<hc from=…>` tag never counts. A plan with an open critique is never offered.
- A campaign created with `fixes_ci: true`, such as the fix-CI campaign, runs no fix-CI preflight.
- Both modes: after the commit, `deliver <slug>` per repository.
- Dispatch through `hand-off-plan plan --reference` within the limit; the fix-CI chore through the plan skill's normal flow with its own acceptance.
- Question routing: the coordinator reads each question, gives it a key, asks Etienne once per key, and relays the answer with `hc send`.
- Batch merge: one `AskUserQuestion` call with up to 4 multi-select questions; each holds 2–4 options; each option label is `Merge <owner>/<repo>#<n>@<sha12>` with "Claude does / You do / Result" lines; a question with one PR gets a second option "Merge none of these". Then, per ticked PR, `ship --approved-head <sha40>` in its worktree and `retire`.
- Codex coordinator: never merges; lists ready worktrees for Etienne's `$finish`.
- Resume: read the campaign folder first, then `fleet-status --campaign`.

Not checked: dotfiles has no Steepfile or Gemfile, so no Steep check runs; signatures are inline RBS comments only.

### Complexity

- `fleet-status`: per repository 1 `git remote get-url`, 1 `git worktree list`, 2 `gh` calls (`run list --branch main --json workflowName,conclusion,status --limit 30`, `pr list --state open`), one glob per worktree; agent records and one process snapshot read once; one `git rev-parse` per running record. 2N `gh` calls in sequence for N repositories.
- `Ledger#move`, `#ask`, `#answer`: one flock, one read, one temp-file write and rename. 10–30 entries.
- `Ledger.campaign_branch?`: one read per campaign folder; a handful of campaigns.
- `ReferencePlan.problems`: two file reads, two `realpath` calls, one SHA-256.
- `MergeApproval.reason`: one linear transcript read, only for `ship` and `gh pr merge`.

### Invariants

- A repository plan with `Deviations: none` passes `commit-plan` and `deliver` only when its reference plan is accepted, critique-closed, unchanged by digest, resolves under `~/.agents/campaigns/` after `realpath`, has no Reference of its own, and its own body equals the reference body plus one `## Repository facts`. Enforced by `ReferencePlan.problems`.
- A missing or other `Deviations` value takes the normal path: own critique and own "accepted". Enforced by `PlanMetadata.inherits?`.
- A ledger entry moves only along the transition table; `fixing_ci` returns only to its paused status. Enforced by `Ledger#move`.
- No new entry starts holding a worker while `HOLDING` entries reach the limit. Enforced by `Ledger#move`.
- An entry is `ready` only with a 40-hex PR head; `dropped` and `blocked_ci` only with a reason. Enforced by `Ledger#move`.
- Two open questions never share a key. Enforced by `Ledger#ask`.
- Every ledger entry is a personal repository. Enforced by `Ledger.create`.
- The ledger is never half-written. Enforced by flock plus temp-file rename in `Ledger`.
- A campaign branch merges only through `ship --approved-head` with a head Etienne ticked in an `AskUserQuestion` option. Enforced by `MergeApproval.reason` and `ship`.
- A merge lands only on the approved head. Enforced by `ship`'s head check and `gh pr merge --match-head-commit`.
- `fleet-status` never aborts on a `gh` failure, lists personal repositories only, and lists only running agents. Enforced by `FleetRepository`.

### Alternatives

- Thin design (ledger in prose, `ReferencePlan` inside `PlanCritique`, any body under `Deviations: none`): rejected; ledger behaviour untested and a mislabelled deviation slips through.
- Deep `Campaign` object (nine public methods, adoption and ship inside it): rejected; merge approval rests on prose, and the object reaches into agent records, plan scripts and `ship`.
- Signed approvals (HMAC journal in the Keychain, recorder and guard hooks, slot diff): rejected; three new hooks and settings edits for little gain, since no hook contains an agent that runs any Bash.

## Design decisions

- The limit counts ledger entries in a `HOLDING` status, one per repository; each repository's worker may open its own implement and review terminals. Adopted sessions count toward the limit.
- `start-delivery` does not change: no campaign flow uses it.
- `ReferencePlan` is called explicitly by `commit-plan` and `deliver`, not hidden in `PlanCritique`, so each name says what it checks.
- The repository plan repeats the reference body so `implement`, `review`, `fill-pr-template` and `deliver` read it unchanged.

## Integration points

- `hand-off-plan` (`herdr-app/.config/herdr-app/scripts/hand-off-plan.sh`) for every worker, with `COORDINATOR` set to the campaign coordinator's terminal.
- herdr-app agent records and the process table through `herdr-app/.local/share/herdr-app-agents` (`RecordStore`, `AgentRecord`, `ProcessTable`).
- `RemoteMatcher` (`claude/.claude/hooks/remote_matcher.rb`).
- `gh` (CI runs, PRs, merge), `hc send` (adoption, answers, worker reports).
- Claude's `--settings` flag for the coordinator and workers on a code root.
- The `plan`, `implement`, `review`, `deliver`, `finish` skills and `autonomous-delivery.md`.

## Files that change

- `agents/.agents/bin/fleet-status` — new command.
- `agents/.agents/skills/campaign/SKILL.md`, `agents/openai.yaml` — new skill, explicit invocation only.
- `agents/.agents/skills/campaign/scripts/ledger.rb`, `campaign-ledger` — ledger object and CLI.
- `agents/.agents/skills/plan/scripts/plan_metadata.rb` — `reference`, `inherits?`.
- `agents/.agents/skills/plan/scripts/reference_plan.rb` — new check.
- `agents/.agents/skills/plan/scripts/commit-plan`, `agents/.agents/skills/deliver/scripts/deliver` — call `ReferencePlan` for inherited plans.
- `herdr-app/.config/herdr-app/scripts/hand-off-plan.sh` — `plan --reference`, `deliver` stage, `HERDR_APP_CODE_ROOT`.
- `agents/.agents/skills/finish/scripts/ship` — `--approved-head`, head pre-check, campaign-branch refusal.
- `claude/.claude/hooks/merge_approval.rb`, `consent-guard.rb` — merge gate.
- `agents/.agents/PLAYBOOK.md` rule 17 (a worker on a reference plan writes `Status: accepted` only with `Deviations: none`; in own-plans mode the coordinator writes it only after Etienne typed "accepted" on a message that showed that plan) and §7a; `claude/.claude/core-values.yml` — one acceptance per campaign, batch merge on Etienne's ticked selection.
- `agents/.agents/skills/plan/SKILL.md` (Auto mode exception for `--reference`), `references/autonomous-delivery.md` (campaign-worker protocol, code-root paths), `agents/.agents/skills/finish/SKILL.md`, `agents/.agents/skills/deliver/SKILL.md` — prose for repository plans and campaign merges.
- `SKILLS-INDEX.md`, `GLOSSARY.md` — new entries.
- Tests: new `test/fleet_status_test.rb`, `test/reference_plan_test.rb`, `test/campaign_ledger_test.rb`, `test/campaign_acceptance_test.rb`, `test/merge_approval_test.rb`; extended `plan_metadata_test.rb`, `commit_plan_test.rb`, `deliver_test.rb`, `ship_test.rb`, `consent_guard_test.rb`, `herdr_app_worker_scripts_test.rb`, `core_values_test.rb`, `autonomy_contract_test.rb`, `delivery_contract_test.rb`, `playbook_test.rb`.

## Order of work

1. Capture a real transcript fixture of a multi-select `AskUserQuestion` (ticked, "Other", cancelled) and pin its `tool_result` and `toolUseResult.answers` shape.
2. Write `test/campaign_acceptance_test.rb` (git fixtures with a temporary `HOME` holding a campaign folder; a reference plan, an inherited repository plan, a deviating one; stub `gh`): the inherited plan commits, the deviating plan is refused, a plain `ship` on the campaign branch is refused, `ship --approved-head` with a ticked token passes the guard. Run it, watch it fail.
3. `PlanMetadata#reference`, `#inherits?` with unit tests.
4. `ReferencePlan.problems` with unit tests; wire it into `commit-plan` and `deliver`.
5. `Campaign::Ledger` and `campaign-ledger` with unit tests.
6. `ship --approved-head`, head pre-check and campaign-branch refusal, with a fake `gh` that refuses a mismatched `--match-head-commit`.
7. `MergeApproval` and the consent-guard call, with the captured fixtures.
8. `fleet-status` with tests.
9. `hand-off-plan.sh plan --reference`, the `deliver` stage, the report form, the campaign-worker protocol and `HERDR_APP_CODE_ROOT`, with `herdr_app_worker_scripts_test.rb` cases.
10. `campaign` skill prose, `openai.yaml`, `SKILLS-INDEX.md`.
11. PLAYBOOK rule 17 and §7a, `core-values.yml`, `plan`/`finish`/`deliver` skill prose, `autonomous-delivery.md`; run the contract tests.
12. Glossary terms.
13. Full `bin/test`, rubocop, shellcheck, markdownlint; acceptance test green.
14. Launch check: start a coordinator in the code-root launch mode and confirm with `/hooks` that only the worktree hooks are active, once each.
15. Acceptance run: launch an own-plans fix-CI campaign over the personal repositories with a red `main`, with this worktree as code root; record evidence with `delivery-evidence record --kind check`.

## Risks

- The acceptance run waits on every red repository and Etienne's answers, so this delivery is long; a blocked repository ends with a stated reason, not a stall.
- The reference-plan mode gets fixture proof only before the merge; its first real run is release-on-merge after the merge.
- Own-plans batch acceptance lets one typed word accept several plans; `campaign-ledger accept` accepts only plans of the last offer whose digest is unchanged, and a word inside a worker report never counts. A coordinator could still misread a report as Etienne's word; the offer record limits what that word can accept.
- The acceptance run's code root covers Claude hooks, scripts and skills named in prompts. A worker that invokes a skill by name still reads the stowed `SKILL.md`; the worker prompt tells it to read skills from the code root instead. Codex never runs in this delivery (`Codex: no`).
- Riskiest part (Etienne, interrogation): the batch-merge gate. Only a structured `AskUserQuestion` answer counts, and plain merges of campaign branches are refused. An agent that writes straight into its own transcript could still forge a ticked answer; the gate stops mistakes and tokens planted in reports or output, not a hostile agent.
- The merge gate fails closed on the raw command text: on a campaign branch only the two exact `ship` forms pass, and any other command that names `ship`, `gh pr merge` or a merge API path is refused. Accepted false positives there: commit messages, `grep ship`, `cat …/ship` and `hc send` text that hold the word `ship`. Known leaks, each a deliberate detour: indirection the text does not show (a script file, an alias, a function, `$CMD`), split spellings such as `sh''ip`, a directory change the `cd` match does not see, such as `env -C` or `git -C`, `gh pr merge <n>` without a repository name in a clone that is not on the campaign branch, and a GraphQL merge (`gh api graphql` with `mergePullRequest`). A `GH_REPO` the session inherited counts as a named repository.
- Adopted sessions predate the campaign and may be step-by-step; the coordinator relays to them but cannot change their plans.
- Sequential `gh` calls make `fleet-status` slow over many repositories; accepted for now.

## Proof

- Red `main` with a newer green workflow shows `red`; only personal repositories → `test/fleet_status_test.rb` `test_lists_personal_repositories_with_ci_state`
- `gh` failure gives `?` and one warning → `test/fleet_status_test.rb` `test_marks_unknown_cells_when_gh_fails`
- Only running agents, under their main checkout → `test/fleet_status_test.rb` `test_lists_running_agents_under_the_main_checkout`
- `--campaign` shows ledger status, reason and waiting mark → `test/fleet_status_test.rb` `test_campaign_mode_adds_ledger_columns`
- Discovery waits for Etienne's confirmation → check: acceptance run, the campaign prints the list and starts nothing before confirmation
- Adopted sessions become `adopted` entries and get one message → check: acceptance run, `fleet-status --campaign` shows the adopted terminals and each got one `hc send`
- Limit counts holders, the rest queue → `test/campaign_ledger_test.rb` `test_refuses_a_holder_beyond_the_limit`
- One "accepted" covers an inherited repository plan → `test/campaign_acceptance_test.rb` `test_inherited_plan_commits_without_its_own_acceptance`
- A deviating repository plan is refused → `test/campaign_acceptance_test.rb` `test_deviating_plan_needs_its_own_acceptance`
- A changed reference is refused by `commit-plan` and `deliver` → `test/reference_plan_test.rb` `test_refuses_a_changed_reference`, `test/deliver_test.rb` `test_refuses_an_inherited_plan_with_a_changed_reference`
- `fixing_ci` returns to the paused status → `test/campaign_ledger_test.rb` `test_fixing_ci_returns_to_paused_status`
- Questions with one key share one answer → `test/campaign_ledger_test.rb` `test_joins_questions_with_the_same_key`
- Only ticked PRs merge → `test/campaign_acceptance_test.rb` `test_ship_with_a_ticked_token_passes_the_guard` and check: acceptance run batch merge, `gh pr view` per PR
- A moved head does not merge → `test/ship_test.rb` `test_moved_head_stops_before_ready`, `test_mismatched_match_head_commit_exits_1_and_keeps_the_branch`
- A token outside a ticked option is refused → `test/merge_approval_test.rb` `test_refuses_token_in_hc_send_report`, `test_refuses_token_in_bash_stdout`, `test_refuses_token_in_compaction_summary`, `test_refuses_token_in_question_text`, `test_refuses_token_in_other_text`, `test_refuses_cancelled_question`
- Plain merges of campaign branches are refused → `test/ship_test.rb` `test_plain_ship_refuses_a_campaign_branch`, `test/consent_guard_test.rb` `test_refuses_gh_pr_merge_on_a_campaign_branch`
- `/finish` outside a campaign is unchanged → `test/ship_test.rb` existing merge tests stay green
- A Codex coordinator never merges → `test/consent_guard_test.rb` `test_refuses_codex_ship_approved_head`
- Own-plans acceptance moves only closed plans → `test/campaign_ledger_test.rb` `test_own_plans_entry_waits_in_awaiting_acceptance`, and check: acceptance run, "accepted" and "accepted <repo>" each commit exactly the plans named
- Fix-CI campaign end to end → check: at least one repository merged through the ticked batch merge (`ship --approved-head`), its `main` green in `fleet-status`, and every other entry named with its current status; recorded with `delivery-evidence record --kind check`. The rest of the campaign finishes after delivery
- Invariant: transitions follow the table, enforced by `Ledger#move` → `test/campaign_ledger_test.rb` `test_refuses_a_transition_outside_the_table`
- Invariant: `ready` needs a 40-hex head; `dropped`/`blocked_ci` need a reason, enforced by `Ledger#move` → `test/campaign_ledger_test.rb` `test_ready_needs_a_full_head`, `test_drop_needs_a_reason`
- Invariant: only personal repositories, enforced by `Ledger.create` → `test/campaign_ledger_test.rb` `test_refuses_a_work_repository`
- Invariant: ledger never half-written, enforced by flock and rename → `test/campaign_ledger_test.rb` `test_concurrent_moves_keep_the_ledger_valid`
- Invariant: reference path resolves under the campaigns folder, enforced by `ReferencePlan.problems` → `test/reference_plan_test.rb` `test_refuses_dot_dot_path`, `test_refuses_symlinked_reference`

Per changed file, the unit tests expected:

- `plan_metadata.rb`: `reference parses a home-relative path and digest`, `inherits? is false without Deviations: none`.
- `reference_plan.rb`: `accepts a linked plan ending in the copied critique`, `refuses an absolute path`, `refuses an unaccepted reference`, `refuses an open reference critique`, `refuses a chained reference`, `refuses a changed body`, `refuses a second extra section`.
- `ledger.rb`: the invariant tests above, `adopted entries may exceed the limit`, `campaign_branch? finds an open entry`, `answer returns every asker`, `fixes_ci campaign refuses fixing_ci`, `accept refuses a repo outside the last offer`, `accept refuses a changed plan digest`, `accept refuses an ambiguous bare name`, `accept moves awaiting_acceptance to delivering`.
- `merge_approval.rb`: the refusal tests above, `accepts a ticked option`, `refuses a short or = form sha`, `checks every ship in one command`, `refuses a missing transcript`.
- `ship`: `approved head adds --match-head-commit`, `refuses --approved-head with --no-merge`, `plain ship unchanged outside a campaign`.
- `hand-off-plan.sh`: `plan --reference implies --auto without --codex`, `refuses --reference with --codex`, `--reference replaces the acceptance instruction`, `deliver refuses an uncommitted or unaccepted plan`, `deliver opens a new row without a change space`, `deliver prompt holds the campaign-worker protocol`, `reports keep word and report path`, `code root passes env, --setting-sources and --settings to nested stages`.

Test setup: `GitFixture` repositories with personal and work origins; `PATH` stubs for `gh` and `hc`; a temporary `HOME` holding the campaign folder; transcript JSONL fixtures captured from a real session.

---
Domain skills applied: software-design, glossary, diagrams, object-oriented-design, ruby-style, dotfiles-maintenance.

## Critique

### Round 1 (claude)

- Typed user messages carry worker reports, `!` output and summaries, so they cannot approve a merge → fixed (MergeApproval counts only a ticked AskUserQuestion option; refusal tests for hc send, bash stdout and summaries)
- A text search of the AskUserQuestion result also matches question text, Other text and cancelled questions → fixed (structured answers by tool_use_id, exact option labels, is_error skipped; tests for each case)
- The gate was opt-in, so plain ship or gh pr merge still merged a campaign branch → fixed (ship and MergeApproval refuse plain merges of a branch Ledger.campaign_branch? knows; /finish elsewhere unchanged)
- Short SHAs, the = form, subshell words and several ship calls were unspecified, and the moved-head test only checked arguments → fixed (40-hex whole word, every ship checked, = form and --no-merge refused, head pre-check before ready, fake gh that refuses a mismatch)
- The acceptance run would use the stowed hooks and old commit-plan → fixed (Etienne chose the real run on worktree code: generated settings file, HERDR_APP_CODE_ROOT for hooks, scripts and skill paths)
- A Codex coordinator cannot batch-merge because its payload has no transcript_path → fixed (a Codex campaign never merges; test that Codex ship --approved-head is refused)
- autonomy_contract_test and delivery_contract_test pin the never-merge wording → fixed (both listed; wording keeps never merge and /finish, adds the ticked selection)
- A plan body of only Repository facts breaks implement, fill-pr-template, deliver and review → fixed (the repository plan repeats the reference body and adds Repository facts; deliver re-runs the check)
- No worker may write Status accepted on a repository plan → fixed (hand-off-plan plan --reference mode writes it with Deviations none; rule 17 says so)
- Nobody coordinates each repository's delivery, and start-delivery runs outside herdr-app → fixed (the --reference worker coordinates its repository up to ship --no-merge and reports Ready; start-delivery no longer changes)
- The state model contradicted its invariant and lacked adopted, awaiting acceptance, fixing CI and reasons → fixed (new states, paused-status edges, reason field, adopted entries count toward the limit)
- Exact text matching will not merge differently worded questions → fixed (Ledger#ask takes a key the coordinator chooses)
- The reference path check and the absolute path in public repositories → fixed (home-relative path, realpath comparison, tests for dot-dot and symlink)
- fleet-status read only the newest run, listed dead sessions and missed worktree paths → fixed (newest run per workflow, ProcessTable filter, cwd mapped to the main checkout)
- The merge question broke rule 27 labels and the two-option minimum → fixed (labels Merge owner/repo#n@sha12, a Merge none option for a single PR)

### Round 2 (claude)

- An inherited plan had no stated place for the Critique section that commit-plan needs last → fixed (Repository facts sits before the copied closed Critique; commit-plan runs both checks; test)
- plan --reference collided with the --codex need and the leave-draft instruction of --auto → fixed (named overrides, copied Codex value, header and Auto mode text, worker-script tests)
- Typed batch acceptance rested on prose with no record of what was shown → fixed (Ledger#offer records plan digests; campaign-ledger accept refuses plans outside the offer or changed; words inside hc tags never count)
- No edge or actor after an acceptance → fixed (awaiting_acceptance goes to delivering through campaign-ledger accept, also for reference-mode deviations)
- A fix-CI campaign would route its own entries into fixing_ci → fixed (fixes_ci flag on create refuses fixing_ci; ledger test)
- The deliver worker had no way to ask mid-run → fixed (campaign-worker protocol with Question and Answer messages, pane stays open; prompt test)
- HERDR_APP_CODE_ROOT did not reach nested stages → fixed (env passed on the worker command line, code-root paths in autonomous-delivery.md; nested-stage test)
- --settings adds to the stowed hooks instead of replacing them → fixed (--setting-sources project,local with a full settings copy; launch check with /hooks before the run)
- The deliver stage could open beside the coordinator → fixed (--new-row when no row record or change space; test)
- Report lines broke the word plus report path protocol → fixed (word plus path kept; repository, PR and head as fixed lines in the report file)
- accepted with a bare repository name is ambiguous → fixed (owner/repo or unique bare name, ambiguous names refused with candidates; test)
- The Campaign term and folder assumed a reference plan → fixed (term covers both modes; reference-plan.md marked reference mode only)
