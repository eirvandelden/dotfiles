# Plan: landscape uses the space-folders layout

Author: Etienne van Delden de la Haije. Status: accepted (2027-01-02). Type: chore. Delivery: autonomous. Codex: no.

## Problem

The `landscape` layout (laptop) comes from eirvandelden/herdr-portrait-layout and draws its spaces with the `folder-bar` sidebar. That sidebar reorders spaces in a way Etienne dislikes. jankeesvw/herdr-space-folders ships `layouts/main-folders.json`: Herdr's `main` layout (0.1.20) with Spaces and Agents drawn by the `space-folders` mod. The installer cannot install that file as `landscape`: a layout entry (`install_herdr_app_layouts`, `install/utils.sh:816`) links `layouts/<entry name>.json`, so the local name must equal the upstream file name (`install/utils.sh:846`).

## Proposed outcome

`landscape` shows jankeesvw's `main-folders` layout, with its folder-order space keys. Its name stays `landscape` everywhere: `f13 l`, `herdr-app do layout.switch --name landscape`, the `layout:landscape` keys section, docs and scripts. `portrait` stays as it is.

## Affected users and systems

- Etienne's herdr-app window on the laptop (macOS) and on SteamOS: both install through task 55.
- Install task `install/tasks/55_install_herdr_app_mods.sh` and `install_herdr_app_layouts` in `install/utils.sh`.
- `packages.conf` (`HERDR_APP_LAYOUTS`), `herdr-app/.config/herdr-app/keys.json`, `herdr-app/.config/herdr-app/settings.json`.
- Docs: `agents/.agents/skills/dotfiles-maintenance/references/herdr-app-cores.md`, `.../herdr-app-look.md`, `GLOSSARY.md`.

## Constraints

- herdr-app names a layout after its file name: upstream README copies `main-folders.json` and switches with `--name main-folders`; keys sections are `layout:<name>`. Layout JSON has no name field (`id` is `root`). So a link `landscape.json -> .../main-folders.json` is the layout `landscape`.
- The existing entry form `<name>=<owner>/<repo>[@X.Y.Z]` keeps working unchanged (portrait uses it).
- One repository has one pin across both arrays (`herdr_app_pins_agree`); jankeesvw/herdr-space-folders stays unpinned in both.
- The main checkout holds unrelated uncommitted edits (claude settings.json, codex config.toml, herdr-app settings.json, nvim lazy-lock, herdr/). This branch leaves them alone.
- Approved permission (autonomous delivery): run install task 55 on this Mac for the live check. It fast-forwards the unpinned clones and re-points `~/.config/herdr-app/layouts/landscape.json`. No gems, packages, system tools, migrations or deploy files are needed.
- Linters: rubocop, shellcheck, yamllint, no-hardwrap (lefthook).

## In scope

- `install_herdr_app_layouts` accepts an optional `:<file>` after the repository: `<name>=<owner>/<repo>[@X.Y.Z][:<file>]`. It links `layouts/<name>.json` to the clone's `layouts/<file>.json`; without `:<file>`, `<file>` is `<name>`.
- `packages.conf`: `landscape=jankeesvw/herdr-space-folders:main-folders`; the format comment names `:<file>`.
- `keys.json`: the `layout:landscape` section binds every space-step key to the folder order, next to `f13 l`: `alt-down`, `ctrl-shift-pagedown`, `f13 ]`, `cmd-alt-]` and `ctrl-alt-cmd-]` → `space-folders.next`; `alt-up`, `ctrl-shift-pageup`, `f13 [`, `cmd-alt-[` and `ctrl-alt-cmd-[` → `space-folders.prev`. Upstream's `ctrl-space shift-n`/`shift-p` pair is left out: this config's leader is `f13`, and `f13 ]`/`f13 [` are its space steps (`f13 shift-n` and `f13 shift-p` are `space.new` and `app.palette`).
- `settings.json`: the `landscape` block becomes the `main` block's values: `pane_gaps` "4", `sidebar_button` "rail", `space_marks` "color", `helpers` "show". `sheet_margin` goes.
- Tests in `test/herdr_app_mods_install_test.rb` and `test/herdr_app_keys_test.rb`; the comment in `test/herdr_app_look_test.rb`.
- Docs: herdr-app-cores.md (layouts paragraph, "Pinned mods and layouts", "Folders"), herdr-app-look.md (landscape line, sandbox steps 1 and 5), the `Layout entry` glossary term, the `install_herdr_app_layouts` usage comment, the `installed_layouts` comment in `test/herdr_app_keys_test.rb`.

## Out of scope

- The portrait layout and its repository, and the `folder-bar`, `pane-header` and `tabs-bottom` mods: they stay, used by portrait only.
- A local copy or edit of `main-folders.json`.
- Renaming the layout to `main-folders`.
- Deduplicating the double link of `mods/space-folders` (from `HERDR_APP_MODS` and from the landscape entry).
- `Panes::DOWNWARD_LAYOUTS`: landscape keeps splitting right.
- Folder-order space steps in portrait: `space-folders.next`/`prev` come from the `space-folders` spaces block, which portrait does not draw (it draws `folder-bar`). Portrait keeps the stock `space.next`/`space.prev`.
- A migration note: the installer re-points the old link itself; only a herdr-app restart is needed.
- The `main` layout's settings block.

## Acceptance criteria

- On a fresh install, `~/.config/herdr-app/layouts/landscape.json` links to `jankeesvw/herdr-space-folders/layouts/main-folders.json` in the clones folder, and `portrait.json` still links to herdr-portrait-layout's `portrait.json`.
- On a machine that has the old landscape link into herdr-portrait-layout, the next install run re-points it to `main-folders.json` without a trash step.
- An entry `landscape=owner/repo:main-folders` whose repository has no `layouts/main-folders.json` fails the task with a message that names `layouts/main-folders.json`.
- An entry with an empty or slashed file (`landscape=owner/repo:`, `landscape=owner/repo:a/b`) fails the task with the expected-format message.
- In landscape, `alt-down`, `ctrl-shift-pagedown`, `f13 ]`, `cmd-alt-]` and `ctrl-alt-cmd-]` are bound to `space-folders.next`, their `up`/`pageup`/`[` twins to `space-folders.prev`, and `f13 l` to `layout.switch:portrait`. No landscape key starts with `ctrl-space`.
- With `HERDR_APP_HOME` on a sandbox that holds the new links, `herdr-app do layout.switch --name landscape` succeeds and `herdr-app status` shows `landscape` with no errors.

## Decisions

- Landscape drops herdr-portrait-layout's landscape layout (folder-bar sidebar) and uses jankeesvw/herdr-space-folders' `layouts/main-folders.json` — Etienne dislikes how the folder-bar sidebar reorders spaces.
- Portrait stays from eirvandelden/herdr-portrait-layout, untouched — no change wanted there.
- The layout keeps the local name `landscape` — renaming everywhere touches more files and breaks habit.
- A `HERDR_APP_LAYOUTS` entry can map a local name to a differently named upstream file, e.g. `landscape=jankeesvw/herdr-space-folders:main-folders` — the installer is the only thing that ties the name to the file.
- No migration note beyond a herdr-app restart — the installer re-points the old link itself.
- `folder-bar`, `pane-header` and `tabs-bottom` stay portrait-only; landscape is upstream main-folders as-is — no local layout to maintain.
- Type: chore — a config switch with a small installer extension; a short interview.
- Delivery: autonomous without Codex — Claude critiques the plan and reviews the code; the live install of task 55 is approved now.
- The landscape settings block copies the main block's values and drops `sheet_margin` — main-folders is Herdr's main layout with folders, and has no `sheet_margin`.
- Accept the double link of `mods/space-folders` — both links point at the same clone path, as portrait's mods already get linked twice.
- Note the settings.json conflict with the main checkout's uncommitted edit as a risk — Etienne resolves it when he pulls main.
- Leave upstream's `ctrl-space shift-n`/`shift-p` out of landscape — herdr-app configuration moved to the `f13` leader, and `ctrl-space` stays free for nvim completion (revises the Decision to merge the whole upstream section).
- In landscape, the stock space-step keys (`f13 ]`, `f13 [`, `cmd-alt-]`, `cmd-alt-[`, `ctrl-alt-cmd-]`, `ctrl-alt-cmd-[`) also step in space-folder order — Etienne wants one order, not two side by side.

## Open questions

None.

## Design

### Domain terms

- **Layout entry** (glossary) gains the optional `:<file>`: `<name>=<owner>/<repo>[@X.Y.Z][:<file>]`; the install task links `layouts/<name>.json` to the clone's `layouts/<file>.json`, `<file>` defaulting to `<name>`. No new term.
- **Shown layout**, **Pin** — unchanged.

### Diagrams

```mermaid
flowchart LR
  E["landscape=jankeesvw/herdr-space-folders:main-folders"] --> C["~/.local/share/herdr-app-mods/jankeesvw/herdr-space-folders"]
  C -- "layouts/main-folders.json" --> L["~/.config/herdr-app/layouts/landscape.json"]
  C -- "mods/space-folders" --> M["~/.config/herdr-app/mods/space-folders"]
  P["portrait=eirvandelden/herdr-portrait-layout"] --> PC["…/eirvandelden/herdr-portrait-layout"]
  PC -- "layouts/portrait.json" --> PL["layouts/portrait.json"]
  PC -- "mods/folder-bar, pane-header, tabs-bottom" --> PM["mods/*"]
```

### Signatures

Not affected: no Ruby code changes; the change is a bash function. `install_herdr_app_layouts "${HERDR_APP_LAYOUTS[@]}"` keeps its call shape; each item may now end in `:<file>`. The entry check becomes: `<name>=<owner>/<repo>[@X.Y.Z][:<file>]`, where `<file>` is non-empty and holds no `/`. Parsing stays inline in the loop, as in `install_herdr_app_mods`.

Not checked: bash, and the tests touched are not Steep-typed.

### Complexity

Not affected: one extra string split per entry.

### Invariants

- The layout link name is always `<name>.json`; only its target changes. Enforced in `install_herdr_app_layouts`.
- A path at the link that is not a link into the clones folder is never replaced (`herdr_app_mod_link_ok`, unchanged).

### Alternatives

- Chosen: optional `:<file>` on the layout entry. Smallest change; mirrors the mod entry's `:<path>`; agreed in the brainstorm.
- Rejected: rename the layout to `main-folders` everywhere — more files, breaks habit (Decisions).
- Rejected: keep a local copy of `main-folders.json` in the stow package — drifts from upstream and must be maintained.

## Design decisions

- No architect agents ran: the brainstorm fixed the entry syntax, and the change is a chore.
- A slashed `<file>` is refused, so the link cannot reach outside the clone's `layouts/` folder.
- The keys test asserts the full `layout:landscape` hash, so a later upstream key change shows up as a deliberate edit.
- "Both should use space-folder order" is read as both key groups in landscape. Portrait cannot: the command lives in the `space-folders` spaces block, which portrait does not draw.

## Integration points

- herdr-app reads `~/.config/herdr-app/layouts/*.json` and `keys.json` `layout:<name>` sections.
- The `space-folders` mod (already installed through `HERDR_APP_MODS`) and its state file `~/.config/herdr-space-folders.json` (not touched).
- Built-in herdr-app mods the upstream layout uses: `sheet-side`, `sheet-tabs`, `sheet-pane`, `files`, `changes`.

## Files that change

- `install/utils.sh` — `install_herdr_app_layouts` parses and uses `:<file>`; usage comment.
- `packages.conf` — landscape entry and format comment.
- `herdr-app/.config/herdr-app/keys.json` — `layout:landscape` keys.
- `herdr-app/.config/herdr-app/settings.json` — `layouts.landscape` block.
- `test/herdr_app_mods_install_test.rb` — fake upstream gets `layouts/main-folders.json`; `test_packages_conf_defines_herdr_app_layouts`, `test_a_fresh_install_links_the_portrait_and_landscape_layouts`, `test_the_task_clones_and_links_a_missing_mod` (portrait mods checked once, space-folders twice) and `test_a_layout_runs_the_check_on_each_mod_link` (portrait mods once) change; `test_a_second_layout_run_changes_nothing` snapshots jankeesvw/herdr-space-folders too; new tests for `:<file>` and for the pin check on a `:<file>` entry.
- `test/herdr_app_keys_test.rb` — `test_f13_l_switches_landscape_to_portrait` becomes `test_landscape_steps_spaces_in_folder_order_and_switches_to_portrait` and expects the full section; the `installed_layouts` comment names `[@X.Y.Z][:<file>]`.
- `test/herdr_app_look_test.rb` — comment on where landscape lives.
- `agents/.agents/skills/dotfiles-maintenance/references/herdr-app-cores.md` — landscape source, entry format, the Folders paragraph (landscape steps in folder order, portrait in Herdr's order).
- `agents/.agents/skills/dotfiles-maintenance/references/herdr-app-look.md` — landscape line; sandbox step 1 copies `main-folders.json` as `landscape.json` and the space-folders mod; step 5 checks main-folders: 4 px gaps, the folder sidebar with its Spaces and Agents lists, the traffic lights over the sidebar, blue focus border (no "no sheet margin" check: main-folders has an 8 px right and bottom margin).
- `GLOSSARY.md` — `Layout entry`.
- `install/tasks/55_install_herdr_app_mods.sh` — header comment only if it names `layouts/<name>.json`.

## Order of work

1. Write the install test for a `:<file>` entry (link target is `layouts/<file>.json`), run it, watch it fail.
2. Add the missing-file and bad-format tests; watch them fail.
3. Change `install_herdr_app_layouts`; run `bin/test test/herdr_app_mods_install_test.rb`.
4. Switch the `packages.conf` entry; update the fake upstream and the packages/fresh-install/check-count expectations.
5. Merge the keys into `layout:landscape`; update the keys test; run `bin/test test/herdr_app_keys_test.rb`.
6. Update the settings block (config, no test).
7. Update docs, glossary and comments.
8. Full suite (`bin/test`, or `env -u FPATH bin/test -j 2` under load) and lefthook linters.
9. Sandbox check per herdr-app-look.md, then the approved live run of the worktree's task: `/Users/etienne.vandelden/Developer/dotfiles/.worktrees/landscape-uses-space-folders-layout/install/tasks/55_install_herdr_app_mods.sh` (`task_bootstrap` reads the `packages.conf` next to the script, so only the worktree's copy installs the new entry).

## Risks

- Merging this branch conflicts with Etienne's uncommitted settings.json edit in the main checkout; the diff touches only the `landscape` block. Named in the PR.
- The live run of task 55 re-points Etienne's landscape link before merge; the window picks it up only after a restart, so nothing changes under him mid-session. `keys.json` and `settings.json` are stowed from the main checkout, so a restart before merge shows main-folders with Herdr-order space keys and the old settings block until the branch merges.
- main-folders needs Herdr's built-in `sheet-side`, `sheet-tabs` and `sheet-pane` mods from Herdr 0.1.20 or later. The Mac runs 0.1.21; the SteamOS version is unchecked, and the installer runs no check on a layout link. An older Herdr there fails at runtime; `ctrl-shift-l` switches back. Named in the PR as a limitation.
- An upstream change to `main-folders.json` lands unpinned on the next install run; `ctrl-shift-l` switches back if it breaks.
- `mods/space-folders` is linked and checked twice per run; harmless, same target.

## Proof

- Fresh install links landscape to main-folders and keeps portrait → `test/herdr_app_mods_install_test.rb` `test_a_fresh_install_links_the_portrait_and_landscape_layouts`
- An old landscape link is re-pointed → `test/herdr_app_mods_install_test.rb` `test_a_layout_entry_with_a_file_repoints_an_old_link`
- Missing upstream file fails naming it → `test/herdr_app_mods_install_test.rb` `test_a_layout_entry_with_a_missing_file_fails`
- Empty or slashed file fails → `test/herdr_app_mods_install_test.rb` `test_a_layout_entry_with_a_bad_file_fails`
- Landscape binds every space-step key to folder order and `f13 l` to portrait → `test/herdr_app_keys_test.rb` `test_landscape_steps_spaces_in_folder_order_and_switches_to_portrait`
- Pin check still reads a `:<file>` layout entry → `test/herdr_app_mods_install_test.rb` `test_a_pinned_layout_entry_with_a_file_clashes_with_an_unpinned_mod`
- Sandbox switch works → check: herdr-app-look.md sandbox steps with the new links, `herdr-app do layout.switch --name landscape`, `herdr-app status` shows `"layout": "landscape"` and `"errors": []`, `herdr-app shot` shows the folder sidebar.
- Live → check: the worktree's `install/tasks/55_install_herdr_app_mods.sh` exits 0 and `readlink ~/.config/herdr-app/layouts/landscape.json` names `main-folders.json`.
- Settings block → check: `ruby -rjson -e 'p JSON.parse(File.read("herdr-app/.config/herdr-app/settings.json"))["layouts"]["landscape"]'`.

Per changed file, the unit tests expected:
- `install/utils.sh`: `install_herdr_app_layouts links layouts/<name>.json to layouts/<file>.json`, `keeps <file> = <name> without :<file>` (existing pinned-layout test), `refuses a missing upstream file`, `refuses an empty or slashed file`; `herdr_app_pins_agree refuses a pinned :<file> layout entry against an unpinned mod entry of the same repository`, `accepts both unpinned`.
- `packages.conf`: `test_packages_conf_defines_herdr_app_layouts` expects the new entry.

Test setup: the existing bare-repo helpers (`make_bare`, `install_layouts`, stub `herdr-app`); the jankeesvw fake upstream gains `layouts/main-folders.json`; the check-count expectations count the space-folders link twice and each portrait mod once.

---
Domain skills applied: glossary, diagrams, dotfiles-maintenance.

## Critique

### Round 1 (claude -p --model opus)

- The portrait mods are checked once after the change, not twice: `test_a_layout_runs_the_check_on_each_mod_link` and `portrait_mods * 2` in `test_the_task_clones_and_links_a_missing_mod` break → fixed (both tests named in Files that change and Test setup, portrait mods counted once, space-folders twice)
- Upstream `ctrl-space shift-n`/`shift-p` make `ctrl-space` a prefix and can swallow nvim's `C-space` completion key → fixed (Etienne: configuration moved to the `f13` leader; the pair is left out, a Decision records it, the criterion says no landscape key starts with `ctrl-space`)
- `f13 ]`, `f13 [`, `cmd-alt-]`, `cmd-alt-[`, `ctrl-alt-cmd-]`, `ctrl-alt-cmd-[` stay Herdr-order while alt-up/alt-down go folder-order, and the Folders paragraph is not in the doc list → fixed (Etienne: both use space-folder order; landscape overrides the six keys, Decision added, Folders paragraph added)
- Sandbox step 5 checks "no sheet margin", which main-folders fails by design → fixed (step 5 rewritten for main-folders in Files that change)
- The folder-order criterion is proved only by a static keys assertion → fixed (criterion reworded to what landscape binds)
- `herdr-app status` may not name the layout → dismissed: `herdr-app status` prints `"layout": "landscape"` today; the Proof line now names that field and `"errors": []`
- SteamOS Herdr version unchecked against main-folders' built-in mods from 0.1.20 → fixed (Risk added, named as a PR limitation)
- A restart before merge shows main-folders with the old keys and settings, because keys.json and settings.json are stowed from main → fixed (stated in Risks)
- Step 9 and the Live proof do not say which checkout's task runs → fixed (worktree path written in both)
- `test_a_second_layout_run_changes_nothing` snapshots PORTRAIT only → fixed (jankeesvw/herdr-space-folders added to the snapshot)
- No test proves `herdr_app_pins_agree` reads a `:<file>` layout entry → fixed (Proof line and unit tests for the clash and the unpinned case)
- The `installed_layouts` comment in the keys test gives the old format → fixed (added to Files that change and In scope)
