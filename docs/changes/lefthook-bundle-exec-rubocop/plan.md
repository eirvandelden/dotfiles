# Plan: lefthook runs `bundle exec rubocop` when the project bundles RuboCop

Author: Etienne van Delden. Status: accepted (2026-12-10). Type: bugfix. Delivery: step-by-step.

## Problem

The shared `lefthook.yml` runs plain `rubocop` in the `pre-commit` and `pre-push` rubocop jobs. A RuboCop plugin that is a GitHub gem, such as `rubocop-dragonruby`, loads only under Bundler. Both jobs then fail with `cannot load such file -- rubocop-dragonruby`, so no commit with a staged `.rb` file and no push can pass in a repo that uses such a plugin.

## Proposed outcome

When a project's `Gemfile.lock` lists `rubocop`, both jobs run `bundle exec rubocop`. Any other project keeps the global `rubocop`.

## Affected users and systems

Etienne and agents in every repo that uses the shared lefthook config, first cozy-builder and triple-triad.

## Constraints

- Keep `unset GIT_DIR` and the existing arguments of each job.
- No `--no-verify`, no global gem install (rule 8).
- The remote config refetches every 24h; `lefthook install` forces it.

## In scope

The `rubocop` job of `pre-commit` and of `pre-push` in `lefthook.yml`, and a test.

## Out of scope

The `erb_lint`, `minitest` and `rspec` jobs; the game repos.

## Acceptance criteria

- A `Gemfile.lock` that lists `rubocop` makes each job run `bundle exec rubocop` with its original arguments.
- No `Gemfile.lock`, or one without `rubocop`, makes each job run plain `rubocop`.

## Decisions

- Choose the runner from `Gemfile.lock` — Etienne chose to fix the hook, and the lock tells whether the project bundles RuboCop.

## Open questions

None.

## Design

Not affected: configuration and a shell conditional, no objects change.

## Files that change

- `lefthook.yml` — the two jobs and their comment.
- `test/lefthook_rubocop_runner_test.rb` — new.

## Order of work

1. Write the test and watch it fail.
2. Change the two jobs.
3. Run `bin/test`.

## Risks

A repo whose lock lists rubocop but has a broken Bundler setup now fails in the hook.

## Proof

- Lock lists rubocop → bundler runner → `test/lefthook_rubocop_runner_test.rb` `test_pre_commit_uses_bundler_when_the_lock_lists_rubocop`
- Lock lists rubocop → bundler runner → `test/lefthook_rubocop_runner_test.rb` `test_pre_push_uses_bundler_when_the_lock_lists_rubocop`
- No lock → plain runner → `test/lefthook_rubocop_runner_test.rb` `test_pre_commit_uses_plain_rubocop_without_a_lock`
- No lock → plain runner → `test/lefthook_rubocop_runner_test.rb` `test_pre_push_uses_plain_rubocop_without_a_lock`
- Lock without rubocop → plain runner → `test/lefthook_rubocop_runner_test.rb` `test_uses_plain_rubocop_when_the_lock_omits_it`

Test setup: a temp project with fake `rubocop` and `bundle` executables on `PATH` that record their arguments; the job scripts come from `lefthook.yml`.

---
Domain skills applied: None.
