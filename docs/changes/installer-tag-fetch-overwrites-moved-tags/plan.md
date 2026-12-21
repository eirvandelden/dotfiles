# Plan: Installer tag fetch overwrites moved tags

Author: Claude (plan stage, auto mode). Status: accepted (2026-12-21). Type: bugfix. Delivery: autonomous. Codex: no.

## Problem

herdr-app mod repositories now publish a moving bare major tag (`0`, `1`, ...) on every release, next to the release tag `X.Y.Z`. The install task keeps each pinned clone detached at its release tag. Two things go wrong once a clone holds a major tag that upstream has since moved.

1. When a pin names a release tag the clone does not have yet, `herdr_app_mod_pin` in `install/utils.sh` runs `git fetch --quiet --tags origin`. Without the force flag, git refuses to update a local tag that upstream moved: it exits 1 ("would clobber existing tag" without `--quiet`; with `--quiet`, as here, stderr stays empty). The task runs under `set -euo pipefail`, so it stops. Etienne cannot move a pin to a new release.
2. Before each sync, `herdr_app_mod_was` records the tag the detached clone sits on with `git describe --tags --exact-match`. When the release and the major tag `0` share that commit, `describe` prints `0` (checked on git 2.56.1: for two lightweight tags on one commit it prints `0` over `0.2.0`). The failed-check advice then reads that name:
   - After a pin bump with a fetch that overwrites the moved `0`, `0` resolves to the new HEAD, so `herdr_app_mod_state` reports `kept`. A failed `herdr-app check` then says "The clone did not move in this run." although it moved, and gives no way back.
   - After a pin change that needs no fetch, the advice says "Set the pin back to 0 in packages.conf", a major tag and not a pin.

Problem 2 stays hidden today, because problem 1 stops the task first and no upstream publishes `0` yet.

Verified on git 2.56.1 in a scratch repository: the plain `fetch --tags` exits 1 after upstream moves tag `0`; the same fetch with `--force` exits 0 and points the local `0` at the new commit. `git describe --tags --exact-match --match '*.*'` prints `0.2.0` on a commit tagged `0` and `0.2.0`, and exits 128 on a commit tagged only by a bare major tag.

## Proposed outcome

- Moving a pin to a new release succeeds, also when upstream moved a tag that the clone already holds. That one fetch overwrites every moved local tag with upstream's.
- When `herdr-app check` fails after a pin change, the advice names the release tag the clone left, `X.Y.Z`, and never a major tag. A pin bump past a moved major tag reports the clone as moved.

## Affected users and systems

- Etienne, when he runs `install.sh` (task 55) or the herdr-app mod functions after he edits a pin in `packages.conf`, and when a mod check fails after that.
- Clones under `~/.local/share/herdr-app-mods/<owner>/<repo>` of mod and layout repositories that publish a moving major tag. `eirvandelden/herdr-space-finder` is the first, through the campaign `align-release-on-merge`.

## Constraints

- This branch merges before the `align-release-on-merge` pull request of herdr-space-finder, so the first moved major tag never breaks an install or its rollback advice.
- Only the tag fetch in `herdr_app_mod_pin`, the `describe` in `herdr_app_mod_was`, the usage comment of `herdr_app_mod_was`, and their tests change, plus the agreed **Major tag** glossary entry.
- No new dependencies, system tools, migrations or deploy files: no permission from playbook rules 8, 9, 11, 12 or 13 is needed.
- Bash 3.2 compatible, like the rest of `install/utils.sh`; shellcheck clean.

## In scope

- The `git fetch` line in `herdr_app_mod_pin` (`install/utils.sh`): add `--force`.
- The `git describe` in `herdr_app_mod_was` (`install/utils.sh`): add `--match '*.*'`, so it names only a tag with a dot (a release tag), and update the function's usage comment.
- Three regression tests in `test/herdr_app_mods_install_test.rb`, each written first and failing before its fix, plus two private test helpers: `tag_major(release)` and `release_and_move_major(release)`. `make_upstream`, `setup` and the shared `describe` helper do not change.

## Out of scope

- Any other installer behaviour; another installer issue gets its own branch.
- Following a moving major tag as a pin. A pin stays `@X.Y.Z` (glossary: **Pin**); a pin that names a major tag would never refetch once that tag is local, but no entry does that and this branch does not support it.
- The unpinned path of `herdr_app_mod_sync` (`git pull --ff-only`).
- `herdr_app_mod_state`, `herdr_app_mod_moved_advice` and `herdr_app_mod_check_failed`: they keep their code; they get the right answer because `was` now names the release.
- The pins in `packages.conf`.

## Acceptance criteria

- A clone pinned at `0.1.0` that also holds major tag `0`: upstream releases `0.99.0` and moves `0` to it; Etienne moves the pin to `0.99.0`; the install succeeds, the clone sits detached at `0.99.0`, and its local tag `0` points at the `0.99.0` commit.
- The same pin bump, but `herdr-app check` fails: the task fails and says "Set the pin back to 0.1.0 in packages.conf", and it does not say "did not move".
- A clone pinned at `0.99.0` that also holds major tag `0` on that commit: Etienne sets the pin back to `0.1.0` and `herdr-app check` fails: the task says "Set the pin back to 0.99.0", not "Set the pin back to 0 ".
- A clone already at its pinned tag still does not fetch (the existing test `test_a_pinned_mod_at_its_tag_does_not_fetch` stays green).
- Existing failed-check reports stay the same where no major tag is involved (the six existing `test_a_failed_check_*` tests stay green).

## Decisions

- herdr mods get a moving bare major tag (0, 1, ...) on every release; let the one tag fetch in `herdr_app_mod_pin` overwrite moved tags, with a test that fails before the fix — Etienne, 2026-12-20 (campaign brainstorm): without the force flag git refuses with "would clobber existing tag" once a tag moves.
- Type bugfix, slug installer-tag-fetch-overwrites-moved-tags, delivery autonomous, Codex no; merged before herdr-space-finder's align-release-on-merge pull request — Etienne, 2026-12-20 (campaign brainstorm): no reason given.
- Touch only that fetch and its test; any other installer issue is a separate branch — Etienne, 2026-12-20 (campaign brainstorm): no reason given. Widened by the next decision for `herdr_app_mod_was`.
- Fix the misreport in this same branch: `herdr_app_mod_was` uses `describe --tags --exact-match --match '*.*'` (or a verified equivalent), with a regression test for a failed herdr-app check after a pin bump past a moved major tag, written first — Etienne, 2026-12-20 (through the coordinator, after the round 1 critique found it): no reason given.
- Add the glossary term **Major tag** at acceptance — Etienne, 2026-12-20 (through the coordinator): no reason given.

## Open questions

None.

## Design

### Domain terms

- **Pin** (glossary) — the optional `@X.Y.Z` of a mod entry or layout entry: the tag its clone stays on, detached.
- **Major tag** (new, agreed) — written to `GLOSSARY.md` at acceptance by the plan skill's glossary step, in its own commit: "**Major tag** — a bare `0`, `1`, ... tag that a mod or layout repository moves to its newest release of that major; the install task overwrites a moved one when it fetches tags, never pins one, and never names one in its rollback advice. Avoid: floating tag."

### Diagrams

Before and after differ in one flag of the fetch and one option of the `describe`.

```mermaid
sequenceDiagram
  participant Task as install_herdr_app_mods
  participant Was as herdr_app_mod_was
  participant Pin as herdr_app_mod_pin
  participant State as herdr_app_mod_state
  participant Git as git (clone)
  Task->>Was: clone dir
  Was->>Git: describe --tags --exact-match --match '*.*'
  Note over Git: before: no --match, prints 0 when 0 and X.Y.Z share HEAD
  Was-->>Task: was = X.Y.Z (else short commit)
  Task->>Pin: clone dir, new tag
  alt new tag missing locally
    Pin->>Git: fetch --quiet --tags --force origin
    Note over Git: before: no --force, a moved local tag aborts the fetch (exit 1)
  end
  Pin->>Git: checkout --detach target
  Task->>State: clone dir, was, tag
  State->>Git: rev-parse was^{commit} vs HEAD
  State-->>Task: moved (before: kept, because 0 had moved to HEAD)
```

### Signatures

Not affected: no Ruby production code. The shell functions keep their names and arguments, `herdr_app_mod_pin <repo dir> <tag>` and `herdr_app_mod_was <clone dir>`. The usage comment of `herdr_app_mod_was` becomes "(the release tag, a tag with a dot, that a detached HEAD sits on; else the short commit; empty without a clone)". The tests add three Minitest methods and two private helpers, `tag_major` and `release_and_move_major`.

Not checked: the dotfiles repository has no Steepfile, and the change adds no Ruby production code.

### Complexity

Not affected: still one `git fetch` per pinned clone whose tag is missing locally and none when it is present, and still one `git describe` per sync.

### Invariants

- A clone at its pinned tag does not contact the remote. Enforced by the `rev-parse` guard before the fetch in `herdr_app_mod_pin`; proven by `test_a_pinned_mod_at_its_tag_does_not_fetch`.
- After a fetch, every tag that upstream has points at upstream's commit in the clone. A tag that exists only locally survives. Enforced by `--force` on the fetch; proven by `test_a_pin_bump_overwrites_a_moved_major_tag`, which checks the moved tag `0`.
- `herdr_app_mod_was` never names a tag without a dot, so the rollback advice never names a major tag. Enforced by `--match '*.*'` in `herdr_app_mod_was`; proven by `test_a_failed_check_after_leaving_the_major_tags_release_names_the_release`.

### Alternatives

- **Chosen: `--force` on the existing `fetch --tags`, and `--match '*.*'` on the existing `describe`.** One flag and one option. The fetch does what the decision says: every tag upstream has points at upstream's commit after it. The `describe` option is the one Etienne named; on a commit with only a major tag it fails and the existing fallback prints the short commit.
- **Fetch only the pinned tag** (`git fetch --quiet --no-tags origin "refs/tags/$tag:refs/tags/$tag" || true`). Writes one new ref and never touches the moved major tag. It needs `|| true`, because a pin that upstream lacks makes git exit 128 under `set -e` before the existing "has no tag" `die` can name the repository and tag. Rejected: it avoids moved tags instead of overwriting them, so it departs from the agreed decision; it needs two edits instead of one flag; a network failure then ends in "has no tag X"; and the stale local `0` still makes the advice say "Set the pin back to 0".
- **Exclude bare numbers instead of matching dots** (`--exclude '[0-9]'`, `--exclude '[0-9][0-9]'`). Rejected: it needs one pattern per digit count, and `*.*` says the positive rule, a release tag has a dot.
- **Prune and refetch tags** (`--prune-tags`). Also deletes local tags that upstream removed. Rejected: broader than the decision, and it removes refs nobody asked to remove.

## Design decisions

- The flag is the long form `--force`, matching the long `--quiet` and `--tags` beside it.
- The pattern is quoted, `--match '*.*'`, so bash never expands it against files in the working directory.
- The tests move the major tag upstream with a `+refs/tags/0:refs/tags/0` push refspec, so the test source and any command that runs it hold no `push --force`, which the consent guard refuses.
- Two private helpers keep the three tests short. `tag_major(release)` tags `0` at an existing release in `finder_work` and pushes `refs/tags/0`. `release_and_move_major(release)` runs `tag_release(work, release)` in `finder_work`, re-points `0` there with `git tag -f 0`, and pushes `main`, `refs/tags/<release>` and `+refs/tags/0:refs/tags/0`.
- `make_upstream`, `setup` and the shared `describe` helper stay as they are. A major tag `0` in the shared upstream would make `describe(FINDER)` print `0` in `test_a_changed_pin_moves_the_clone_to_the_new_tag` and break it.

## Integration points

- `install/tasks/55_install_herdr_app_mods.sh` calls `install_herdr_app_mods` and `install_herdr_app_layouts`. Both call `herdr_app_mod_was` before the sync and reach `herdr_app_mod_pin` through `herdr_app_mod_sync`, so layouts get both fixes too.
- `herdr_app_mod_state` and `herdr_app_mod_moved_advice` read `was`; their code does not change.
- herdr-space-finder's `align-release-on-merge` release flow, which creates and moves the major tag.

## Files that change

- `test/herdr_app_mods_install_test.rb` — three regression tests and the two private helpers `tag_major` and `release_and_move_major`.
- `install/utils.sh` — `--force` on the fetch in `herdr_app_mod_pin`; `--match '*.*'` on the `describe` in `herdr_app_mod_was`, with its usage comment updated.
- `GLOSSARY.md` — the **Major tag** entry, in its own commit at acceptance (`docs: glossary terms for installer-tag-fetch-overwrites-moved-tags`).

## Order of work

1. Write `test_a_pin_bump_overwrites_a_moved_major_tag` and both helpers. Run it with `bin/test test/herdr_app_mods_install_test.rb` (or `ruby -Itest test/herdr_app_mods_install_test.rb -n <name>`) and watch it fail for the right reason: the install exits non-zero and the clone's local tag `0` still points at the `0.1.0` commit. Do not wait for "would clobber existing tag": the fetch runs with `--quiet`, and then git prints nothing (checked on git 2.56.1). To confirm the cause once, run the same fetch by hand in the test's clone without `--quiet`.
2. Add `--force` to the fetch in `herdr_app_mod_pin`. The test passes.
3. Write `test_a_failed_check_after_a_pin_bump_past_a_moved_major_tag_names_the_previous_release` and `test_a_failed_check_after_leaving_the_major_tags_release_names_the_release`. Watch both fail for the right reason: the first prints "The clone did not move in this run.", the second prints "Set the pin back to 0 in packages.conf".
4. Add `--match '*.*'` to the `describe` in `herdr_app_mod_was` and update its usage comment. Both tests pass.
5. Run the whole test file, then `bin/test`, `rubocop test/herdr_app_mods_install_test.rb` and `shellcheck install/utils.sh`.

## Risks

- `--force` on a tag fetch overwrites a tag that someone made by hand inside a clone. These clones are install-managed caches under `~/.local/share/herdr-app-mods`, so nothing of value lives there.
- `--force` covers every tag in that fetch, not only major tags. A release tag `X.Y.Z` that upstream re-points now follows upstream without a warning; before, the install failed loudly. This happens only on the fetch path, when a pin names a tag the clone does not have; a clone at its pinned tag never fetches, so it never moves. Accepted: it is what the decision "overwrite moved tags" asks for.
- `--match '*.*'` also hides a dotless tag that is not a major tag. Pins are `X.Y.Z` by the `packages.conf` format, so the advice still names every tag a pin can take; a clone on a commit with only dotless tags falls back to the short commit, as an untagged commit does today.
- A commit message or command that holds `--force` can trip the consent guard. Describe the change in the commit message without the literal flag, for example "Let the tag fetch of a pinned mod overwrite moved tags".

## Proof

- A pin bump succeeds after upstream moved major tag `0`, and the clone's `0` follows upstream → `test/herdr_app_mods_install_test.rb` `test_a_pin_bump_overwrites_a_moved_major_tag`
- A failed check after that pin bump names the previous release and does not say "did not move" → `test/herdr_app_mods_install_test.rb` `test_a_failed_check_after_a_pin_bump_past_a_moved_major_tag_names_the_previous_release`
- A failed check after leaving a release that shares its commit with `0` names the release, not `0` → `test/herdr_app_mods_install_test.rb` `test_a_failed_check_after_leaving_the_major_tags_release_names_the_release`
- A clone at its pinned tag does not fetch → `test/herdr_app_mods_install_test.rb` `test_a_pinned_mod_at_its_tag_does_not_fetch` (existing)
- Existing failed-check reports are unchanged → `test/herdr_app_mods_install_test.rb` `test_a_failed_check_fails_the_task`, `test_a_failed_check_after_a_pull_names_the_rollback`, `test_a_failed_check_after_a_tag_move_names_the_previous_tag`, `test_a_failed_check_after_moving_off_a_branch_says_to_remove_the_pin`, `test_a_failed_check_after_leaving_an_untagged_detached_commit_names_only_the_checkout`, `test_a_failed_check_without_a_move_names_no_rollback` (existing)
- Invariant: after a fetch every tag upstream has points at upstream's commit in the clone, enforced by `--force` in `herdr_app_mod_pin` → `test/herdr_app_mods_install_test.rb` `test_a_pin_bump_overwrites_a_moved_major_tag`
- Invariant: `herdr_app_mod_was` never names a major tag, enforced by `--match '*.*'` in `herdr_app_mod_was` → `test/herdr_app_mods_install_test.rb` `test_a_failed_check_after_leaving_the_major_tags_release_names_the_release`

Per changed file, the unit tests expected, named as behaviour:

- `install/utils.sh`: `herdr_app_mod_pin overwrites a moved local tag when it fetches`, `herdr_app_mod_was names the release tag, not the major tag, on a shared commit` (the regression tests above, through `install_mods`).

Test setup: the existing `make_upstream` bare repository for `FINDER` (tags `0.1.0`, `0.2.0` and the `packages.conf` pin). The shared setup does not change; each test makes the major tag itself. `0.99.0` is the new release: it sits far above any real pin, so a later pin edit in `packages.conf` (which `pins_for` turns into an upstream tag) does not collide with it.

- Test 1: `tag_major("0.1.0")`, then `install_mods(FINDER_PIN % "0.1.0")`, then `release_and_move_major("0.99.0")`, then `install_mods(FINDER_PIN % "0.99.0")`. Assert success, `head(FINDER)` equal to the clone's `refs/tags/0.99.0^{commit}`, and the clone's `refs/tags/0^{commit}` equal to that commit. Compare commits, not `describe` output, because two tags then share the commit.
- Test 2: as test 1, but the second install runs with `check_status: 1`. Assert failure, a match for `/Set the pin back to 0\.1\.0 in packages\.conf/`, and no match for `/did not move/`.
- Test 3: no `tag_major`; `release_and_move_major("0.99.0")` creates `0` upstream. Then `install_mods(FINDER_PIN % "0.99.0")` (a fresh clone, so no fetch runs into the moved tag), then `install_mods(FINDER_PIN % "0.1.0", check_status: 1)`. Assert failure, a match for `/Set the pin back to 0\.99\.0 in packages\.conf/`, and no match for `/Set the pin back to 0 in/`. This test fails before step 4 with or without the fetch fix, so it isolates the `describe` change.

---
Domain skills applied: software-design, glossary, diagrams.

## Critique

### Round 1 (Claude Opus, fresh session)

- After the fix, a pin bump past a moved `0` stores `was=0`, the forced fetch moves local `0` to HEAD, and `herdr_app_mod_state` reports `kept`, so a failed check gets the advice "did not move"; the Risks claim that this already happens today was wrong because no upstream publishes `0` yet → fixed (Risks entry rewritten to describe the `kept` misreport and drop the "already happens" claim; a Flagged concern keeps the agreed scope as the chosen side; the targeted-fetch alternative now notes its own wrong advice; the scope question goes to Etienne as a `Decision needed:` line)
- Order of work expected "would clobber existing tag" in stderr, but the fetch runs with `--quiet` → fixed (checked on git 2.56.1: stderr is empty; step 1 now expects a non-zero exit with local `0` still on the `0.1.0` commit, and the Problem section says the same)
- The glossary entry for **Major tag** contradicted the "touch only that fetch and its test" decision and the file list → fixed (the entry is now only proposed; it lands through the plan skill's glossary step in its own commit, only if Etienne agrees the term, and the agreement is a `Decision needed:` line)
- The invariant "every local tag equals upstream's" overstated `--force`, and the `--prune-tags` alternative appeared twice → fixed (invariant and proof line now say every tag upstream has points at upstream's commit; the duplicate bullet is gone)

### Round 2 (Claude Opus, fresh session)

- The glossary entry the Decisions agree was missing from Constraints and Files that change → fixed (Constraints now names the Major tag glossary entry, and Files that change lists `GLOSSARY.md` with its own commit at acceptance)
- The fifth acceptance criterion covered six existing `test_a_failed_check_*` tests but its Proof line named four → fixed (the criterion says six, and the Proof line adds `test_a_failed_check_fails_the_task` and `test_a_failed_check_after_a_pull_names_the_rollback`)
- The test setup could be read as a change to the shared upstream, which would break `test_a_changed_pin_moves_the_clone_to_the_new_tag` through the unmatched `describe` helper, and the helper count disagreed across sections → fixed (two named helpers, `tag_major` for tests 1 and 2 and `release_and_move_major` for all three, the same in every section; the plan states that `make_upstream`, `setup` and the shared `describe` helper do not change, and why)
- The planned usage comment "never a bare major tag" claimed more than `--match '*.*'` enforces → fixed (the comment now says "the release tag, a tag with a dot, that a detached HEAD sits on")
