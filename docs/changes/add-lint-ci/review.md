# Review: add-lint-ci

## Round 1 — 2026-11-30T09:31Z — 00f8bd94

Policy: no `REVIEW.md` or `REVIEW.local.md` at the repository root; the reviewer defaults (`new-repo-setup/references/REVIEW.md`) apply.

Checks run locally: `bin/test` green (131 files, 102 runs, 0 failures); `test/zsh_docker_prompt_test.rb` green (5 runs). All four `Lint` job commands pass on this branch's tree, and on `origin/main` (cf00bc7a) with this branch's diff applied: shellcheck sh/bash and zsh clean, yamllint exit 0 (warnings only), markdownlint no-hardwrap clean, rubocop 151 files with no offence. The branch is 10 commits behind `origin/main`; rebase before delivery (rule 20).

Compliance: every file in "Files that change" changed as planned and nothing else did. The unit tests named in `## Proof` exist. No existing test was weakened, skipped or deleted. Acceptance criteria: the four failure-path criteria have no evidence (see the Important finding); "this PR shows four green jobs" can only be shown after `deliver` opens the PR.

- [x] Important: The failure-path proof is missing. Plan step 5 (a scratch draft PR with one offence per linter, each job red on its own diagnostic) has not run: no such PR exists, and `gh run list --workflow lint.yml` finds no run at all. The workflow fires only on `pull_request` and on a push to `main`, so the pushed branch alone never triggers it, and plan step 4 cannot be confirmed before a PR exists. Run step 5 and record which job failed on which diagnostic. — `.github/workflows/lint.yml:8` → dismissed: Etienne chose local offence fixtures over a scratch PR this session (the playbook allows only `deliver` to open PRs); each job command exits 1 on its offence (recorded as `red-*` evidence), and the green Lint run on the delivery PR proves the workflow wiring.
- [x] Nit: The workflow has no `permissions:` block, so the push-to-`main` run gets the repository's default token scope. All four jobs only read; `permissions: contents: read` at the top level is enough. — `.github/workflows/lint.yml:10` → fixed (Limit the Lint workflow token to read access)
- [x] Nit: The `docker` stub glues the `ps` output into `printf`'s format string, with a `%b` that has no argument. It works for the two fixtures, but a `%` or `\` in the data would be read as a format directive. Pass the data as an argument (`printf '%s' …`) instead. — `test/zsh_docker_prompt_test.rb:64` → fixed (Pass the docker stub output to printf as an argument)
- [x] Nit: `$(prompt_char)` forks a subshell on every prompt only to make `PROMPT_CHAR` visible to shellcheck. `precmd` already rebuilds `PROMPT` on every prompt, so appending `"${PROMPT_CHAR} "` outside the `$'…'` string gives the same output and the same shellcheck result without the fork or the extra function. — `zsh/.config/zsh/prompt.zsh:82` → fixed (Append PROMPT_CHAR to the prompt without a subshell per prompt)

## Round 2 — 2026-11-30T09:56Z — 96792617

Policy: no `REVIEW.md` or `REVIEW.local.md` at the repository root; the reviewer defaults (`new-repo-setup/references/REVIEW.md`) apply.

The branch is rebased on `origin/main` (cf00bc7a, 0 commits behind). Checks run locally on HEAD: `bin/test` green (139 files, 97 runs, 0 failures); rubocop with `rubocop/.rubocop.yml` over the whole tree, 150 files, no offence; shellcheck sh/bash and zsh clean; yamllint exit 0; markdownlint no-hardwrap clean.

Round 1's three fixes hold. `permissions: contents: read` is at the top of `lint.yml`. The docker stub passes the `ps` output to `printf '%b'` as an argument, so a `%` in the data is no longer a directive. `precmd` appends `"${PROMPT_CHAR} "` after the `$'…'` string; `precmd` rebuilds `PROMPT` on every prompt, so a changed `PROMPT_CHAR` still shows on the next prompt, and `test_prompt_renders_the_prompt_char` stays green.

Bugs: none found. The `docker` functions now keep `containers` and `container` local, quote the array for `select`, and do nothing on empty `docker ps` output, as the tests show. Security: none found; the workflow runs no untrusted PR input in a shell and has a read-only token. Compliance: unchanged from round 1; the failure-path proof stays dismissed by Etienne's choice. Design: no Ruby production code changed, so no signature or Demeter findings.

No findings.
