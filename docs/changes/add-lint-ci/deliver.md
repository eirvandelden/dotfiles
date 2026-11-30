# Delivery account: add-lint-ci

## Behaviour delivered

A `Lint` workflow runs the jobs `rubocop`, `shellcheck`, `yamllint` and `markdownlint` on every pull request and on every push to `main`, with no path filter and a read-only token. Each job lints the whole tracked tree with the same commands and configs as lefthook. Unlike lefthook's `no-hardwrap` job, the CI job fails on a violation.

The violations the baseline found are fixed: 8 shellcheck warnings in `docker.zsh` and `prompt.zsh`, and 33 markdown hard wraps in three files. `test/zsh_docker_prompt_test.rb` pins the zsh behaviour.

## Evidence

- Lint: rubocop (150 files), shellcheck (sh, bash and zsh), yamllint and markdownlint all pass on the rebased head, recorded with `delivery-evidence`.
- Tests: `bin/test` passes, 139 files, 0 failed.
- Failure proof: each job's command exits 1 on a temporary file with one offence, recorded as `red-*` checks.

## Review outcome

Round 1 raised one Important finding and three nits. The Important finding (a scratch PR as failure proof) is dismissed, because Etienne chose local offence fixtures. The three nits are fixed in their own commits. Round 2 found nothing.

## Limitations

- The red-job proof ran locally, not on GitHub. The green `Lint` run on the pull request proves the workflow wiring.
- Rubocop gems are unpinned, so a new release can turn `main` red without a change.
- One full `bin/test` run failed on `test/delivery_preflight_test.rb` under parallel load; it passed alone and on the rerun.
