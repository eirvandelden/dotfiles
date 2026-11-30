# Plan: Add lint jobs to CI

Author: Etienne van Delden. Status: accepted (2026-11-30). Type: chore. Delivery: autonomous. Codex review: no.

## Problem

CI runs the tests only (`Dotfiles tests`, `Statusline command test`). The linters that lefthook runs on commit (rubocop, shellcheck, yamllint, markdownlint no-hardwrap) run only on a local machine, so a PR can reach CI with lint errors that nothing in CI reports.

## Proposed outcome

Every pull request and every push to `main` runs a lint check for rubocop, shellcheck, yamllint and markdownlint no-hardwrap. A lint error turns the check red. The check reports on every PR, so `ship` always finds CI results.

## Affected users and systems

Etienne and the agents that open PRs here. `.github/workflows/`, the lint config in `rubocop/`, `markdownlint/` and `yamllint/`, and the files the baseline run flags.

## Constraints

- Editing `.github/workflows/` is approved by Etienne's request (playbook rule 13).
- No new dependency in the repository. Tool installs happen inside the CI job only; pin versions the way the existing workflow does (markdownlint-cli is pinned, rubocop gems are unpinned).
- The new jobs use the same commands and configs as `lefthook.yml`. One deliberate difference: lefthook's `no-hardwrap` job always exits 0 and skips when the tool is missing; the CI job fails on a violation.
- The new workflow does not edit the existing test workflows.
- No linter disable comments and no lint config edits to pass (playbook rule 2).

## In scope

- A new workflow `.github/workflows/lint.yml`, named `Lint`, on `pull_request` and on `push` to `main`, with no path filter. One job per linter: `rubocop`, `shellcheck`, `yamllint`, `markdownlint`.
- Every job lints the whole tracked tree (`git ls-files`), so the result does not depend on what a PR touches.
- Fix the violations the baseline run found, so the first run is green: 8 shellcheck warnings in `zsh/.config/zsh/functions/docker.zsh` and `zsh/.config/zsh/prompt.zsh`, and 33 `no-hardwrap` errors in `agents/.agents/skills/rails-ui/SKILL.md`, `docs/plans/worktree-init-hostname.md` and `.github/copilot-instructions.md`.
- Confirm that the new workflow runs on the PR and passes.

## Out of scope

- Other lefthook jobs (stylelint, eslint, erb_lint, fixme/nocommit greps, branch guard).
- Branch protection and required-check settings.
- Changes to `ship` or `finish`.
- Changes to the existing test workflows.

## Acceptance criteria

- A PR with a rubocop offence fails the `rubocop` job of the `Lint` workflow.
- A PR with a shellcheck warning in a `.sh`, `.bash` or `.zsh` file fails the `shellcheck` job.
- A PR with a yamllint error fails the `yamllint` job.
- A PR with a hard-wrapped markdown paragraph fails the `markdownlint` job.
- This chore's own PR shows all four `Lint` jobs running and green on GitHub.

## Decisions

- Cover rubocop, shellcheck, yamllint and markdownlint — Etienne chose all four.
- Deliver autonomous, no Codex review — Etienne chose it; this also approves the workflow edit.
- Missing CI means missing lint, not missing tests — the repository already has passing test workflows.
- Rewrite the 8 zsh warnings away, so zsh is linted whole-tree — Etienne chose it over changed-files-only and over skipping zsh.

## Open questions

None.

## Design

### Domain terms

Not affected: no domain object changes. Terms used: lefthook job, whole-tree lint.

### Diagrams

Not affected: no object model changes.

### Signatures

Not affected: no Ruby code changes. The zsh fixes touch shell functions only.

Checked by: steep check

### Complexity

Not affected: four parallel CI jobs, each under a few minutes; the whole-tree lint reads about 500 tracked files.

### Invariants

Every PR gets four `Lint` checks, because the workflow has no path filter. The workflow file proves this by construction.

### Alternatives

- One `Lint` job running all four linters in sequence: rejected, one failure hides the others and a single log mixes four tools.
- Lint only the files a PR changes: rejected, the result then depends on the diff and old violations stay hidden.
- Reuse lefthook in CI (`lefthook run pre-commit --all-files`): rejected, it pulls in stylelint, eslint, erb_lint and the branch guard, which are out of scope and need extra installs.

## Design decisions

- Each job checks `command -v` for its tool and installs a missing one with `apt-get` before linting, so a runner image change cannot break the job. Version policy: shellcheck and yamllint follow the runner image or Ubuntu's package; rubocop gems are unpinned; `markdownlint-cli` is pinned to 0.48.0.
- rubocop runs `rubocop -c rubocop/.rubocop.yml --force-exclusion` over the whole tree, because the repository has no root `.rubocop.yml` and lefthook relies on the stowed home config. The baseline of that command is clean (141 files).
- Rubocop gems are installed with `gem install`, unpinned, copying the list in `dotfiles-tests.yml`, because that workflow already works and `packages.conf` has the same unpinned policy.
- yamllint runs with `-c yamllint/.config/yamllint/config`, because the stowed `~/.config/yamllint/config` does not exist on a runner.
- markdownlint runs with `--config markdownlint/.config/markdownlint/no-hardwrap.json --rules markdownlint/.config/markdownlint/no-hardwrap.cjs`, from the repository, for the same reason, with `markdownlint-cli@0.48.0` as in `dotfiles-tests.yml`.
- The zsh fixes keep the files valid zsh and make them pass the existing `shellcheck -S warning -s bash` command; they do not need to run under bash. Build arrays with a `while read` loop and `"${containers[@]}"`, split `local x=$(…)` into declare then assign, and drop the unused `local status`. `PROMPT_CHAR` is used by the deferred prompt string (`prompt.zsh:75`, with `PROMPT_SUBST`), so it stays and its use is made visible to shellcheck without a disable comment. No `shellcheck disable` comments.

## Integration points

GitHub Actions (`ubuntu-latest`), `ruby/setup-ruby@v1`, `actions/checkout@v4`, npm registry for `markdownlint-cli`. The `finish`/`ship` scripts read the new checks through `gh pr checks`.

## Files that change

- `test/zsh_docker_prompt_test.rb` — new Minitest file for the zsh functions.
- `.github/workflows/lint.yml` — new workflow with four jobs.
- `zsh/.config/zsh/functions/docker.zsh`, `zsh/.config/zsh/prompt.zsh` — remove the 8 shellcheck warnings without changing behaviour.
- `agents/.agents/skills/rails-ui/SKILL.md`, `docs/plans/worktree-init-hostname.md`, `.github/copilot-instructions.md` — join hard-wrapped paragraphs.

## Order of work

1. Fix the markdown hard wraps, run the markdownlint command over `git ls-files '*.md'`, expect no error.
2. Write `test/zsh_docker_prompt_test.rb`: with a stub `docker` on `PATH`, `docker_bash` and `docker_mysql` pick from several containers and do nothing on empty output; the prompt string still renders `PROMPT_CHAR`. Run it, watch it fail or pass on the old code as a baseline, then fix the zsh warnings, run the shellcheck commands (expect none) and the test (expect green), then `bin/test`.
3. Add `.github/workflows/lint.yml`; run every job's command locally, expect green; run `yamllint` on the workflow file.
4. Push the branch. Confirm on GitHub that the four `Lint` jobs run and pass (`gh pr checks`).
5. Prove a failure turns the check red: open a draft PR from a scratch branch holding one offence per linter, check that each job fails on its own diagnostic, then close the PR and delete the branch.

## Risks

- Unpinned rubocop gems: a new release can add offences and turn `main` red with no change. Same exposure as the existing test workflow; accepted.
- The zsh rewrite changes working shell code. The new test pins its behaviour first; the fix stays minimal.
- A runner without `shellcheck` or `yamllint` fails the first run; the fix is an `apt-get` step.

## Proof

- A PR with a rubocop offence fails the `rubocop` job → check: scratch-PR run of step 5 shows the `rubocop` job red.
- A PR with a shellcheck warning fails the `shellcheck` job → check: scratch-PR run shows the `shellcheck` job red.
- A PR with a yamllint error fails the `yamllint` job → check: scratch-PR run shows the `yamllint` job red.
- A PR with a hard-wrapped paragraph fails the `markdownlint` job → check: scratch-PR run shows the `markdownlint` job red.
- This PR shows all four jobs green → check: `gh pr checks` lists `rubocop`, `shellcheck`, `yamllint` and `markdownlint` with pass.
- Existing behaviour holds → check: `bin/test` is green.

Configuration has no tests. The zsh edits are code, so they get unit tests:
- `test/zsh_docker_prompt_test.rb`: `docker_bash` picks a container, `docker_mysql` picks a container, both do nothing on empty `docker ps` output, the prompt string still renders `PROMPT_CHAR`.

---
Domain skills applied: software-design (Not affected), diagrams (Not affected).

## Critique

### Round 1 (Codex)

- The failure proof cannot run as written, since the workflow does not trigger on pushes to a scratch branch. → fixed (step 5 opens a draft PR from the scratch branch)
- RuboCop configuration is incomplete, because the repository has no root `.rubocop.yml`. → fixed (CI passes `-c rubocop/.rubocop.yml --force-exclusion`; the whole-tree baseline is clean)
- `PROMPT_CHAR` is used by the deferred prompt string, so removing it changes the prompt. → fixed (design keeps it and makes its use visible without a disable comment)
- Loading the zsh files does not prove preserved behaviour. → fixed (new `test/zsh_docker_prompt_test.rb` with a stub `docker`)
- The claimed local/CI agreement excludes lefthook's always-zero exit for markdownlint. → fixed (constraint names the difference)
- The design overstates Bash compatibility of the zsh files. → fixed (requirement is valid zsh that passes the existing shellcheck command)
- Tool availability needs a defined setup path. → fixed (each job installs a missing tool first; version policy stated)
