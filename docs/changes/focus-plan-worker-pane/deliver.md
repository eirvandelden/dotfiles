# Delivery account: focus-plan-worker-pane

## Behaviour delivered

- An interactive plan hand-off opens its worker pane in the worktree and gives it focus once the agent is up, so the Files and Changes panels follow the worktree. `plan --auto` and `implement` keep the previously focused pane.
- `hand-off-plan.sh plan` takes `--brainstorm <file>`. The worker treats the decisions in it as agreed and interviews only the rest. A missing, empty or non-regular file, or the option on another stage, exits 1 before any worktree exists.
- The plan skill uses the pane hand-off by default in herdr-app on the main checkout. It writes one brainstorm file per hand-off.

## Evidence

- Tests: the full suite, 138 files, 0 failures, on the final commit.
- Lint: rubocop (149 files), shellcheck at warning level and markdownlint, all clean on the final commit.
- Live check on the personal core: `herdr-app-pane open --new-row --focus` moved `focused_pane` to the new pane. The panels were not read.

## Check results

- Every acceptance criterion has its named test, and the Claude reviewer confirmed it in round 5.

## Review outcome

- Codex round 1: 3 findings, all fixed. Codex round 2: no findings.
- Claude round 3: 1 nit, fixed. Round 4: 1 important finding and 3 nits, all fixed. Round 5: no findings.
- The Important finding of round 4 asked for the live panel proof. The plan's Proof line was amended instead, with a recorded decision.

## Limitations

- The Files and Changes panels were not read live, and the work core was not exercised. Etienne confirms both once.
- Codex reviewed up to `d7c1fc29`. Later commits were reviewed by the Claude reviewer only.
