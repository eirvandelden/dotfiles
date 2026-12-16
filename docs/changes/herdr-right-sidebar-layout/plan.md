# Plan: Split the right sidebar layout and golden-ratio into their own repositories

Author: Etienne van Delden de la Haije. Status: accepted (2026-12-11). Type: refactor. Delivery: autonomous. Codex review: no.

## Problem

The right sidebar layout (`layouts/right.json`, `mods/tabs-right`, `mods/pane-right`) and the `golden-ratio` mod live as stowed files in the dotfiles `herdr-app` package. Nobody else can install them, and they cannot be released on their own, the way `herdr-space-finder` is. `install.sh` installs mods from a repository but never a layout. Each run of `install.sh` pulls every mod to its newest commit: there is no record of the installed version and no way back to an older one when a new version breaks something. The agent lists `agents-done` and `agents-blocked`, with `; d` and `; b`, are dead weight: the space finder replaced them.

## Proposed outcome

- `eirvandelden/herdr-right-sidebar-layout` is a public repository with `layouts/right.json`, `mods/tabs-right` and `mods/pane-right`, without a `golden-ratio` node, released with semver.
- `eirvandelden/herdr-golden-ratio` is a public repository with the `golden-ratio` mod, released with semver; its own plan makes it work on the active layout.
- `install.sh` installs the layout, its mods and golden-ratio from those repositories, and installs Etienne's herdr repositories at the version `packages.conf` pins. Updating is editing the pin; going back is setting an older pin.
- The dotfiles repository no longer holds the moved files, `agents-done` or `agents-blocked`.

## Affected users and systems

- Etienne, in every herdr-app window on every machine that runs `install.sh`.
- Anyone who installs the layout or golden-ratio from GitHub or herdr.dev, and picks a release.
- Two new public GitHub repositories, each with a local checkout under `~/Developer/` and its own plan.
- `herdr-space-finder`, which gets pinned at its existing release `0.2.0`.
- Dotfiles: `packages.conf`, `install/utils.sh`, `install/tasks/55_install_herdr_app_mods.sh`, the `herdr-app` package (`layouts/right.json`, `mods/*`, `keys.json`), `.gitignore`, the herdr-app tests, `GLOSSARY.md`, and the `dotfiles-maintenance` references `herdr-app-look.md` and `herdr-app-cores.md`.

## Constraints

- Branch `right-layout-trim` is merged (`c23ef6b9`); the start condition holds.
- `install_herdr_app_mods` refuses to replace a path at a link location that is not a link into the clones folder. On a machine with the old stow setup, `~/.config/herdr-app/mods/{tabs-right,pane-right,golden-ratio,agents-done,agents-blocked}` are real folders with per-file stow links, and `layouts/right.json` is a stow link.
- herdr-app documents no mod that runs outside a layout node: a `place: none` mod runs only where a layout places it.
- `herdr-app check` checks mod folders only; there is no layout check command.
- `tabs-right`, `pane-right` and `right.json` are clones of shipped herdr-app files (`sheet-tabs`, `pane`, `main.json`) with listed hand edits and mirror edits; `test/herdr_app_look_test.rb` proves they differ from the shipped files only in those edits.
- `right.json` sets its root `theme` to the Personal pair (`solunized-light-blue`, `solunized-dark-blue`), which only the dotfiles `herdr-app/themes/` ships; another person who installs the layout lacks those themes.
- herdr-app writes `jsconfig.json` and `*.d.ts` into every mod folder it loads; after the move those folders are the clones.
- `keys.json` `layout:right` is Etienne's own config and stays in dotfiles. `settings.json` holds the Personal theme pair as its global `theme`, which the layout without a root theme uses; it holds no other layout setting.
- `/bin/bash` 3.2 runs the install task: no associative arrays, and an empty array under `set -u` is unbound.
- Never run stow (rule 12). The stowed change reaches `~/.config/herdr-app/` only through the main checkout after merge.
- Approved permissions: create both GitHub repositories as public and push to them; agents tag `0.1.0` (signed) and create the GitHub Release in each new repository after its pull request merges; add `HERDR_APP_LAYOUTS`, the golden-ratio entry and the pins to `packages.conf`; the new repositories may add the dev tooling herdr-space-finder has (`package.json`, eslint, the node test runner). No gems, system tools, migrations or deploy files.

## In scope

Coordination, in this pane after acceptance:

- Create `~/Developer/herdr-right-sidebar-layout` and `~/Developer/herdr-golden-ratio`, each with one bare initial commit, and push each as a public GitHub repository.
- Start one plan agent per repository with `hand-off-plan plan <slug> --brainstorm <file>` from inside that repository, with this pane as coordinator. The brainstorm files carry the repository decisions below.
- Watch both repository pull requests with Monitor until both are merged, then tag and release `0.1.0` in each, then check that each default branch holds its files and the tag.

Repository plans (their own pull requests; this plan only briefs them):

- Layout repository: move `layouts/right.json` without the `golden-ratio` node, `mods/tabs-right`, `mods/pane-right`, and their tests (`herdr_app_look_test.rb` layout and clone parts, `herdr_app_pane_right_test.rb`, the package test's right-layout part), keeping the hand-edit and mirror-edit tests, so the clones stay minimal diffs of the shipped files and upstream fixes backport easily. Add semver: `CHANGELOG.md` in Keep a Changelog form, the version in `package.json`, `0.1.0`. Note the `space-folders` dependency. Carry the glossary terms **Mirror edit**, **Sheet**, **Sheet margin** and **Program ink**, and the root theme test. Decide how the public layout handles its root `theme`, so that another person's install works and Etienne's right layout still shows the Personal pair. Ignore `jsconfig.json` and `*.d.ts`.
- golden-ratio repository: the first pull request moves `mods/golden-ratio` and `herdr_app_golden_ratio_test.rb` unchanged, ignores `jsconfig.json` and `*.d.ts`, adds semver as above, and is released as `0.1.0`. How it runs on the active layout (a setting that names the layout is fine) comes in a later pull request and release of that repository; the dotfiles change does not wait for it.

Dotfiles change, after both releases exist:

- `packages.conf`: a new `HERDR_APP_LAYOUTS` array with `right=eirvandelden/herdr-right-sidebar-layout@0.1.0`; `HERDR_APP_MODS` gets `golden-ratio=eirvandelden/herdr-golden-ratio@0.1.0:mods/golden-ratio` and pins `space-finder` at `@0.2.0`; `space-folders` stays unpinned. Format comments for both arrays.
- `install/utils.sh` and task 55: the optional `@X.Y.Z` pin for both arrays, and layout installs (design A below).
- Remove `layouts/right.json`, `mods/tabs-right`, `mods/pane-right`, `mods/golden-ratio`, `mods/agents-done` and `mods/agents-blocked` from the `herdr-app` package, and the two `mods/*` lines from `.gitignore`.
- `keys.json`: remove `; d` and `; b`.
- Tests: drop the moved files' tests and the agent-list tests; keep the theme and settings tests; add the installer tests in `## Proof`.
- Docs: `GLOSSARY.md` drops **Agent list**; drops **Mirror edit**, **Sheet**, **Sheet margin** and **Program ink** (they move to the layout repository); drops **Host module**, **Mod copy**, **Module stub**, **Linked mod folder**, **Path import** and **Stowed mod** when nothing left in dotfiles uses them; gains **Pin**, **Mod entry** and **Layout entry**; `herdr-app-look.md` and `herdr-app-cores.md` point to the new repositories and describe pins.
- The pull request and the delivery account hold the one-time `trash` command for the old stow folders.

## Out of scope

- How golden-ratio runs on the active layout: the golden-ratio repository's plan decides it.
- The repositories' RECIPE.md, preview, README, CI and licenses: their own plans.
- Versioning the dotfiles repository itself.
- Pinning `space-folders`, which is not Etienne's repository.
- Verifying tag signatures at install time.
- Migrating old stow folders automatically.
- The `layout:right` keys; the herdr TUI `vv.golden-ratio` plugin and the nvim `golden-ratio` plugin.
- Catching a mod name that both `HERDR_APP_MODS` and a layout's `mods/` provide.

## Acceptance criteria

- On a machine that ran the one-time `trash` command and then the install task, `~/.config/herdr-app/layouts/right.json` links into `~/.local/share/herdr-app-mods/eirvandelden/herdr-right-sidebar-layout/layouts/right.json`, and `mods/tabs-right` and `mods/pane-right` link into that clone's `mods/` folders; `herdr-app check` passes on both mods.
- On the same machine, `mods/golden-ratio` links into the golden-ratio clone, and `herdr-app check` passes on it.
- The layout clone and the golden-ratio clone sit detached at tag `0.1.0`; the space-finder clone sits at `0.2.0`.
- A new commit on a pinned repository's default branch does not reach the machine on the next run; the space-folders clone still fast-forwards.
- Changing `space-finder@0.2.0` to `@0.1.0` and running the task puts the clone at `0.1.0`: going back works. Removing the pin puts it back on the default branch.
- A pin to a tag the repository lacks fails the task with a message naming the repository and the tag.
- One repository pinned at two different versions across the entries fails the task before any clone moves, naming the repository and both pins.
- When `herdr-app check` fails after a tag move, the message says to set the pin back to the earlier tag (or commit) and run the task again. When it fails on a run that moved nothing, the message names no rollback.
- A layout entry whose repository has no `layouts/<name>.json` fails with a message naming the repository and the file.
- A real file or folder at a layout or mod link location is left alone, and the task fails with a message naming it.
- With no upstream change in between, running the task twice changes no link and no clone HEAD the second time.
- A pinned clone that already sits at its tag needs no network access on the next run.
- `ctrl-shift-l` reaches the right layout, which looks as before, in the Personal pair; only the golden-ratio resize is missing until its repository's mechanism ships.
- `; d` and `; b` open nothing; the dotfiles repository holds no `agents-done`, `agents-blocked`, `golden-ratio`, `tabs-right`, `pane-right` or `layouts/right.json`.
- The dotfiles change starts only after both repository pull requests are merged and both `0.1.0` releases exist.

## Decisions

- Set the Personal theme pair in settings.json, also colouring main — Etienne chose it over a right-only setting
- Split the right layout into its own repository `eirvandelden/herdr-right-sidebar-layout`, released as a separate mod like herdr-space-finder — so it can be released on its own.
- Start only after branch `right-layout-trim` is merged — the trim changes `layouts/right.json` and `tabs-right`.
- The layout repository holds `layouts/right.json`, `tabs-right` and `pane-right`, with no history — keeping history with filter-repo was rejected.
- `golden-ratio` does not move into the layout repository and is dropped from its `layouts/right.json` — it is not part of the right sidebar layout.
- `golden-ratio` becomes its own repository `eirvandelden/herdr-golden-ratio`, in scope of this plan — one plan coordinates both moves.
- golden-ratio works on the active layout Etienne selects, not on every layout; a setting or configuration that names the layout is fine; the golden-ratio repository's plan finds the mechanism — its goal matches the herdr TUI plugin and the nvim plugin of the same name.
- Each new repository is created by its own asynchronous agent with its own plan inside that repository; the dotfiles change comes last — as for space-finder.
- Each new repository starts with a bare initial commit; its plan moves the files in a pull request — the same start as space-finder.
- The dotfiles change starts once both repositories are public with their files on the default branch, even when golden-ratio does not yet run — the layout split does not depend on golden-ratio's mechanism.
- This pane watches both repository pull requests with Monitor until both are merged — no message for Etienne to remember.
- `agents-done` and `agents-blocked`, with `; d` and `; b`, are removed in the dotfiles change — the space finder replaced them.
- `install.sh` gets a way to install a layout from a repository — so the layout repository is installable.
- A new `HERDR_APP_LAYOUTS` array, one `<name>=<owner>/<repo>` entry per layout, links `layouts/<name>.json` and every `mods/*` folder of that repository — it follows herdr.dev's layout-folder convention, and a layout that gains a mod needs no dotfiles change.
- Old stow folders move over by a one-time `trash` command in the pull request, not by installer code — few machines, simplest design.
- Both new repositories support semver; versioning applies to Etienne's herdr repositories (herdr-space-finder, herdr-golden-ratio, herdr-right-sidebar-layout), never to the dotfiles repository — others and Etienne must be able to go back to an older version when a new one breaks something.
- `packages.conf` pins those repositories with an optional `@X.Y.Z`; install.sh checks out exactly that tag and never pulls a pinned clone; updating is editing the tag, going back is setting an older one — packages.conf acts as the lock file, like Bundler's, without a new file.
- Pinning is bundled into this plan — Etienne's choice.
- Agents tag `0.1.0` and create the GitHub Release in each new repository after its merge — fewer steps for Etienne.
- Installer design A, the smallest change to the existing helpers — Etienne wants minimal changes from the original sources, so updates and fixes from upstream backport easily.
- Type refactor — the change moves code without changing what the layout does.
- Deliver autonomously, with a Claude critique and a Claude review, no Codex — the dotfiles part is config and one install function.

## Open questions

None.

## Design

### Domain terms

- **Pin** (new) — the optional `@X.Y.Z` after the repository in an entry: the tag its clone stays on, detached. Avoid: lock, version (alone).
- **Mod entry** (new) — one item of `HERDR_APP_MODS`, `<name>=<owner>/<repo>[@X.Y.Z]:<path>`.
- **Layout entry** (new) — one item of `HERDR_APP_LAYOUTS`, `<name>=<owner>/<repo>[@X.Y.Z]`; it installs `layouts/<name>.json` and every `mods/*` folder of its repository.
- **Clone** — the checkout at `$HERDR_APP_MODS_DIR/<owner>/<repo>`; mod entries and layout entries share it, so one repository has one pin.
- **Agent list**, **Mirror edit** — leave this glossary (the first is removed, the second moves to the layout repository).

### Diagrams

Before:

```mermaid
flowchart TD
  task["55_install_herdr_app_mods.sh"] --> mods["install_herdr_app_mods"]
  mods --> ok["herdr_app_mod_link_ok"]
  mods --> sync["herdr_app_mod_sync: clone or pull --ff-only"]
  mods --> check["herdr_app_mod_check"]
  check -->|fails| failed["herdr_app_mod_check_failed: ORIG_HEAD advice"]
```

After (design A):

```mermaid
flowchart TD
  task["55_install_herdr_app_mods.sh main"] -->|"1 both arrays"| agree["herdr_app_pins_agree"]
  task -->|"2"| mods["install_herdr_app_mods"]
  task -->|"3"| layouts["install_herdr_app_layouts"]
  mods --> ok["herdr_app_mod_link_ok"]
  layouts -->|"layout link + each mod link"| ok
  mods --> state["herdr_app_mod_state / herdr_app_mod_was"]
  layouts --> state
  mods --> sync["herdr_app_mod_sync"]
  layouts --> sync
  sync -->|"pinned"| pin["herdr_app_mod_pin"]
  mods --> check["herdr_app_mod_check"]
  layouts -->|"per mod link"| check
  check -->|"fails"| failed["herdr_app_mod_check_failed"]
```

Clone states:

```mermaid
stateDiagram-v2
  [*] --> OnBranch : clone, unpinned
  [*] --> AtTag : clone, pinned
  OnBranch --> OnBranch : pull --ff-only
  OnBranch --> AtTag : pin added
  AtTag --> AtTag : pin changed, or no move
  AtTag --> OnBranch : pin dropped, check out default branch, then pull
```

### Signatures

Bash functions in `install/utils.sh`, each with a `# Usage:` comment as the existing helpers have. RBS does not apply to bash.

Unchanged:

- `herdr_app_mod_link_ok <link> <mods dir>` — true when the link path is free or a link into the clones folder; also guards the layout file link.

Changed:

- `herdr_app_mod_sync <repo dir> <repo url> [tag]` — clones when missing; with a tag, calls `herdr_app_mod_pin` and never pulls; without a tag on a detached HEAD, checks out the default branch (`origin/HEAD`), then `pull --ff-only`.
- `herdr_app_mod_check <name> <link> <clone dir> <cloned|pulled|moved|kept> [was]` — passes `was` on.
- `herdr_app_mod_check_failed <name> <clone dir> <cloned|pulled|moved|kept> [was]` — `pulled` keeps the ORIG_HEAD advice; `moved` says: set the pin back to `<was>` in packages.conf and run the task again; `kept` says the clone did not move in this run and names no rollback.
- `install_herdr_app_mods "${HERDR_APP_MODS[@]}"` — splits `@tag` off the repository, reads `was` before the sync, passes the tag to the sync, reads the state after it, and passes state and `was` to the check.

New:

- `herdr_app_mod_pin <repo dir> <tag>` — `rev-parse -q --verify refs/tags/<tag>^{commit}`; only when that fails, `fetch --quiet --tags origin` and resolve again, or die `herdr-app: <owner>/<repo> has no tag <tag>`; `checkout --quiet --detach` only when HEAD differs.
- `herdr_app_mod_state <clone dir> <was> <tag>` — called after the sync: prints `cloned` for a fresh clone; `kept` when HEAD still equals `was`; `moved` when HEAD changed and there is a tag or `was` was detached; else `pulled`.
- `herdr_app_mod_was <clone dir>` — prints the tag at HEAD (`describe --tags --exact-match`), else the short commit.
- `herdr_app_pins_agree <entry>...` — dies when two entries name one repository with different pins (`a/b@0.1.0` and `a/b@0.2.0`, or `a/b` and `a/b@0.2.0`), naming the repository and both; no associative array.
- `install_herdr_app_layouts "${HERDR_APP_LAYOUTS[@]}"` — per entry: check the format `*=*/*` without `:` and split the tag; check the layout link; read `was`; sync; read the state; die naming the repository and `layouts/<name>.json` when missing; check every `<clone>/mods/*/` link before the first `ln`; link the layout; link each mod folder and check it. Logs the restart hint.

Task 55 `main`: `herdr_app_pins_agree` over both arrays, then `install_herdr_app_mods`, then `install_herdr_app_layouts ${HERDR_APP_LAYOUTS[@]+"${HERDR_APP_LAYOUTS[@]}"}`.

Not checked: bash has no Steep; shellcheck runs through lefthook.

### Complexity

Git calls per entry, counting `was` and the state; network access is at most one clone, fetch or pull per entry, and none for a pinned clone whose tag is already local.

| Case | Git calls | Network |
|---|---|---|
| Unpinned, existing clone, on its branch | 4 (today 1) | 1 pull |
| Unpinned, leaving a pin | 7 to 8 | 1 pull |
| Pinned, already on its tag | 4 | none |
| Pinned, moving to a tag already local | 5 | none |
| Pinned, moving to a new tag | 6 | 1 fetch |
| Fresh clone, unpinned | 1 | 1 clone |
| Fresh clone, pinned | 3 | 1 clone |

A layout adds no git calls per mod folder and one `herdr-app check` per folder. `herdr_app_pins_agree` is O(n²) string comparisons over about five entries.

### Invariants

1. A link path holds nothing or a link into the clones folder — `herdr_app_mod_link_ok` before every `ln`; for a layout, before the first `ln`.
2. One repository has one pin across both arrays — `herdr_app_pins_agree`, before any sync.
3. A pinned clone stays detached at its tag and is never pulled — `herdr_app_mod_pin`, and `herdr_app_mod_sync` returns before the pull.
4. An unpinned clone is on its default branch after a run — `herdr_app_mod_sync`.
5. With no upstream change in between, a second run changes no link, no HEAD and no reflog entry — `herdr_app_mod_pin` skips a needless fetch and checkout; `ln -sfn` to the same target changes nothing.
6. No layout link exists without `layouts/<name>.json` — the guard after the sync in `install_herdr_app_layouts`.
7. ORIG_HEAD advice appears only after a pull; a tag move says to set the pin back to the earlier version; a run that moved nothing names no rollback — `herdr_app_mod_state` after the sync and `herdr_app_mod_check_failed`.

### Alternatives

- **A. Smallest change (chosen).** Extends the existing `herdr_app_mod_*` helpers. Costs: the two install loops repeat the link-and-check lines; the check functions grow positional arguments; helper names keep `mod`; a foreign folder at a layout's mod link stops the run after the clone moved.
- **B. Deep module.** A clone module (`herdr_app_clone_sync`, `_dir`, `_back`) and a link module (`herdr_app_link`), with a `refs/herdr-app/before` ref and a run-wide memory. Rejected: a bigger diff away from the existing code, which Etienne wants kept close to its source.
- **C. B with A's up-front pin check.** Rejected for the same reason.

Two architects ran: smallest change, and deep module.

## Design decisions

- Pins are bare `X.Y.Z` tags, as herdr-space-finder tags them.
- The tag names the clone's version; `herdr-app check` still runs on every mod link, pinned or not.
- `space-finder` is pinned at its existing `0.2.0`.
- Repository slugs for the hand-offs: `move-right-sidebar-layout` and `move-golden-ratio`.
- Two refinements of design A from the critique, which keep its shape: the state is read after the sync (adding `kept`), and a pinned clone fetches only when its tag is not local.

## Integration points

- GitHub: `gh repo create`, pull requests, `gh pr view --json state`, `gh release create`.
- `~/.agents/bin/hand-off-plan` with `--brainstorm` and `COORDINATOR`, and the `Plan ready:` / `Delivery done:` lines from each repository pane.
- `install_herdr_app_mods` and its tests; `herdr-app check`.
- herdr-app's loader of `layouts/<name>.json` and `mods/<name>/`.

## Files that change

Dotfiles:

- `packages.conf` — `HERDR_APP_LAYOUTS`, the golden-ratio entry, pins, format comments.
- `install/utils.sh` — design A.
- `install/tasks/55_install_herdr_app_mods.sh` — pins check and the layouts call; header comment.
- `herdr-app/.config/herdr-app/layouts/right.json`, `mods/tabs-right/*`, `mods/pane-right/*`, `mods/golden-ratio/*`, `mods/agents-done/*`, `mods/agents-blocked/*` — removed.
- `herdr-app/.config/herdr-app/keys.json` — `; d` and `; b` removed.
- `.gitignore` — the two `herdr-app/.config/herdr-app/mods/*` lines removed.
- `test/herdr_app_mods_install_test.rb` — the new tests; fixtures gain tags and a layout repository, because the task runs over the real `packages.conf` entries.
- `test/herdr_app_look_test.rb` — keeps only the tests that read the theme files and `settings.json` (`test_settings_leave_the_accent_to_the_theme`, `test_settings_theme_names_existing_theme_files`, `test_each_owned_theme_has_a_theme_file`, `test_the_herdr_app_themes_match_ghosttys_solunized_colors`, `test_the_themes_match_the_solunized_dist`); every test that reads `right.json`, `tabs-right` or `pane-right`, `test_the_root_theme_is_the_blue_pair` included, moves to the layout repository.
- `test/herdr_app_package_test.rb` — file list without the moved files; right-layout, agent-list and mod-folder tests removed.
- `test/herdr_app_keys_test.rb` — no `; d` and `; b`.
- `test/herdr_app_golden_ratio_test.rb`, `test/herdr_app_pane_right_test.rb` — removed; `test/herdr_app_mod_copy.rb` removed when nothing else uses it.
- `GLOSSARY.md`, `agents/.agents/skills/dotfiles-maintenance/references/herdr-app-look.md`, `herdr-app-cores.md` — terms and pointers.

Outside dotfiles: the two new repositories, through their own plans.

## Order of work

Coordination, in this pane:

1. Preflight: `gh auth status`, tag signing configured (`git config --get user.signingkey`), `herdr-app` installed. Report every missing item together.
2. Create both local repositories with a bare initial commit; `gh repo create eirvandelden/<repo> --public --source . --push`.
3. Write a brainstorm file per repository in its `.git/herdr-app/`, with the repository decisions from `## In scope`; run `COORDINATOR=$HC_TERMINAL_ID ~/.agents/bin/hand-off-plan plan <slug> --brainstorm <file>` from inside each.
4. On both `Delivery done:` lines, start one Monitor loop on `gh pr view <url> --json state` for both move pull requests until both are MERGED. A later golden-ratio pull request for the mechanism is not waited for.
5. In each repository: pull main, `git tag -s 0.1.0 -m 0.1.0`, push the tag, `gh release create 0.1.0` with its CHANGELOG section. Check with `git ls-remote --tags` and a scratch clone that the files and the tag exist.

Dotfiles change, through the implement stage:

6. Write the acceptance test `test_a_layout_links_its_json_and_each_mod_folder`, run it, watch it fail.
7. Write the pin tests; watch them fail.
8. Change `install/utils.sh` and task 55 until the new and existing installer tests pass.
9. Update `packages.conf` and the fixtures; run the installer tests.
10. Remove the moved and agent-list files, `; d` and `; b`, the `.gitignore` lines; update the herdr-app tests.
11. Update `GLOSSARY.md` and the two references.
12. Run `bin/test` and the lefthook linters.
13. Evidence: run the task against scratch folders with `env -u HERDR_APP_MODS_GIT_BASE HERDR_APP_MODS_DIR=<scratch>/mods HERDR_APP_HOME=<scratch>/home`; record each `readlink`, each clone's `git describe --tags`, and `herdr-app check` results. Then change the scratch `space-finder` pin to `0.1.0`, run again, and record the move back.

## Risks

- A repository pull request never merges: the dotfiles change waits. Monitor reports; this pane asks Etienne after a long wait.
- A pinned clone with local edits refuses the checkout: the task dies with git's message, which is the wanted behaviour.
- Removing `layouts/right.json` from dotfiles before the trash command runs leaves a dangling link, and herdr-app falls back to `main`; the PR states the order.
- golden-ratio does not run until its repository ships the mechanism (accepted).
- A layout's mod folder that clashes with a `HERDR_APP_MODS` name silently wins (out of scope).
- `herdr-space-finder` ignores `*.d.ts` but not `jsconfig.json`; its pinned clone shows an untracked `jsconfig.json`, and a release that starts tracking that name would make the checkout fail. Proposed as a follow-up in that repository, not bundled here.

## Proof

- Layout links and checks → `test/herdr_app_mods_install_test.rb` `test_a_layout_links_its_json_and_each_mod_folder`, `test_a_layout_runs_the_check_on_each_mod_link`.
- Golden-ratio link → `test/herdr_app_mods_install_test.rb` `test_packages_conf_lists_golden_ratio`, plus check: step 13.
- Clones sit at their pins → `test_a_pinned_mod_checks_out_its_tag_detached`, plus check: step 13 `git describe --tags`.
- A pinned clone ignores new commits; an unpinned one fast-forwards → `test_a_pinned_mod_never_pulls`, `test_a_second_run_fast_forwards_and_keeps_the_link`.
- Going back and dropping a pin → `test_a_changed_pin_moves_the_clone_to_the_new_tag`, `test_an_entry_that_loses_its_pin_returns_to_the_default_branch`, plus check: step 13.
- Unknown tag → `test_an_unknown_tag_fails_naming_repo_and_tag`.
- Two pins for one repository → `test_one_repo_with_two_pins_fails_before_any_clone`.
- Advice after a failed check → `test_a_failed_check_after_a_tag_move_names_the_previous_tag`, `test_a_failed_check_after_a_pull_names_the_rollback`, `test_a_failed_check_without_a_move_names_no_rollback`.
- No network for a pinned clone at its tag → `test_a_pinned_mod_at_its_tag_does_not_fetch` (the upstream is made unreachable before the second run).
- Missing layout file → `test_a_layout_without_its_json_fails_naming_repo_and_file`.
- Foreign paths left alone → `test_the_task_refuses_a_foreign_path_at_the_link`, `test_a_layout_refuses_a_foreign_file_at_the_layout_link`, `test_a_layout_refuses_a_foreign_folder_at_a_mod_link`.
- Second run changes nothing → `test_a_second_pinned_run_changes_nothing`, `test_a_second_layout_run_changes_nothing`.
- The right layout looks as before → check: after merge and the trash command, Etienne runs install.sh and switches with `ctrl-shift-l`; `herdr-app status` names no layout error.
- `; d` and `; b` gone; moved files gone → `test/herdr_app_keys_test.rb` `test_the_leader_map_binds_every_row`, `test/herdr_app_package_test.rb` `test_the_package_holds_only_etiennes_files`.
- The dotfiles change waits for both merges and releases → check: step 5's `git ls-remote --tags` output in the delivery account.
- `packages.conf` defines the layouts array → `test_packages_conf_defines_herdr_app_layouts`.
- Invariants 1–7 → the tests above, as listed per invariant in `### Invariants`.

Per changed file:

- `install/utils.sh` (through task 55): every test above in `test/herdr_app_mods_install_test.rb`.
- `herdr-app` package: `test_the_package_holds_only_etiennes_files`, the keys tests, the theme tests.

Test setup: `make_bare` gains a `tag:` option and a layout fixture with `layouts/right.json` and `mods/*`; `make_upstream` reads each entry's pin from the real `packages.conf` (the existing `bash_array` helper) and tags that version, so editing a pin never turns the suite red; the pin tests call the functions with their own fixture entries; entry tests source `install/utils.sh` and call the functions with fixture entries, as `test/install_node_runtime_test.rb` does.

---
Domain skills applied: glossary, software-design, diagrams, dotfiles-maintenance.

## Critique

### Round 1 (claude opus)

- The public `right.json` names the Personal pair, which only dotfiles ships, and `test_the_root_theme_is_the_blue_pair` reads `right.json`, so the look test cannot keep "only the theme tests" → fixed (constraint added; the layout repository brief decides the root theme so others' installs work and Etienne keeps the Personal pair; that test moves with the layout; the look test's kept tests are named)
- The golden-ratio brief puts the mechanism in the pull request the dotfiles change waits for, against the Decision that the dotfiles change does not wait for it → fixed (first pull request moves the files and releases 0.1.0; the mechanism comes in a later pull request; Monitor waits only for the move)
- Installer tests that hand-write the pinned tags turn red on every pin update → fixed (fixtures read each pin from `packages.conf` with `bash_array` and tag that version; pin tests use their own fixture entries)
- `herdr_app_mod_state` reports `moved` when HEAD already sat on the tag, so a failed check advises going back to the same tag → fixed (state is read after the sync; new `kept` state names no rollback; new test)
- Pinned clones fetch on every run → fixed (fetch only when the tag does not resolve locally; new criterion and test; complexity table updated)
- Invariant 5 and the "runs twice" criterion conflict with the space-folders fast-forward → fixed (both limited to "with no upstream change in between")
- The glossary cleanup misses the layout terms and the mod-test terms, and omits **Mod entry** → fixed (Sheet, Sheet margin, Program ink move with Mirror edit; Host module, Mod copy, Module stub, Linked mod folder, Path import, Stowed mod drop when unused; Mod entry added)
- The new repositories do not ignore the files herdr-app writes into the clones → fixed (both briefs ignore `jsconfig.json` and `*.d.ts`; the space-finder gap is a risk with a proposed follow-up)
- The `moved` advice names a `git checkout` that the next run undoes → fixed (advice says to set the pin back and run the task again)
