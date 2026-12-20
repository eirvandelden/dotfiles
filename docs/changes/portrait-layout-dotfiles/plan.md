# Plan: Install the portrait layout and let new panes follow the layout

Author: Etienne van Delden de la Haije. Status: accepted (2026-12-20). Type: feature. Delivery: autonomous. Codex: no.

## Problem

The `portrait` layout (repository `eirvandelden/herdr-portrait-layout`, plan 1 of the portrait-layout project, merged there as 0a03034) loads today only through four hand-made links from `~/.config/herdr-app` into the main checkout `~/Developer/herdr-portrait-layout`. No install task knows it, another machine does not get it, and links into a worktree broke once `/finish` removed that worktree. In `portrait` the panes area is tall and narrow (a portrait monitor), yet `; f`, `; g`, `; i` and the stage terminals of `herdr-app-pane` still open new panes to the right, as they do in the right-bar layout.

## Proposed outcome

`packages.conf` installs `portrait` the way it installs `right`: task 55 clones the repository and links `layouts/portrait.json` and its three mods. New panes follow the shown layout: in `portrait` they open downwards, in every other layout they open as they do today.

## Affected users and systems

- Etienne, on every machine that runs the dotfiles install (macOS and SteamOS).
- `packages.conf` `HERDR_APP_LAYOUTS` and task 55 (`install/tasks/55_install_herdr_app_mods.sh`, `install/utils.sh`).
- herdr-app `keys.json` (`f13 f`, `f13 g`, `f13 i`) and `settings.json` (`layouts` block).
- `herdr-app-pane` (`herdr-app/.local/share/herdr-app-pane/panes.rb`): every stage hand-off (`hand-off-plan`, `start-review`), `open-pr-dash` (`--unlisted`) and `worktree-pane open`.

## Constraints

- Approved permissions: none needed from playbook rules 8, 9, 11 or 13. No package, system tool, migration or deploy file changes.
- Rule 12: agents never create, change or remove links under `~/.config/herdr-app`. The switch-over from the hand-made links is Etienne's step after merge.
- Task 55 refuses a link that does not point into `~/.local/share/herdr-app-mods` (`herdr_app_mod_link_ok`, `install/utils.sh:645`). The four hand-made links must go before task 55 runs.
- herdr-app runs on SteamOS too: no macOS-only assumptions.
- Never touch Etienne's own herdr-app window or the `default` core during delivery. The install is verified in a temporary HOME; `panes.rb` is verified against faked herdr-app replies (`test/herdr_app_harness.rb`).
- Etienne's main checkout has unrelated local edits (`settings.json` `space_marks: letter`, `codex/.codex/config.toml`, `neovim/.config/nvim/lazy-lock.json`, untracked `herdr/`). None go into this change.
- Open branch `yazi-markdown-herdr-viewer` edits `packages.conf`, `test/herdr_app_mods_install_test.rb` (the expected check list at line 44, `make_upstream`), `GLOSSARY.md` and the "Etienne's herdr repositories are pinned" sentence of `herdr-app-cores.md`. Whichever branch lands second rebases and resolves those files. Its `yazi/.config/yazi/bin/markdown-pane` also maps `portrait` to `down` from `herdr-app status`: a third place that names the downward layout.
- Code (`panes.rb`) has tests; configuration has none. Existing config assertions in `test/herdr_app_mods_install_test.rb` and `test/herdr_app_keys_test.rb` are kept in step.

## In scope

- `packages.conf`: add `portrait=eirvandelden/herdr-portrait-layout` (unpinned) to `HERDR_APP_LAYOUTS`, after `right`.
- `keys.json`: a `layout:portrait` section that repeats `f13 f`, `f13 g`, `f13 i` with `direction: down` and the same argv; the `global` entries stay as they are.
- `settings.json`: a `layouts.portrait` block with `window_strip: off`.
- `panes.rb`: in `portrait`, every placement that splits (`column`, `unlisted`, `new_row`, `worktree`) opens down; elsewhere, and when the status answer names no layout, today's directions hold.
- `test/herdr_app_keys_test.rb`: its guards also read `layout:*` sections (`all_actions`, the prefix check), and a test pins `layout:portrait` `f13 f/g/i` to the global entries with `direction: down`.
- Docs: `agents/.agents/skills/dotfiles-maintenance/references/herdr-app-cores.md` ("Pinned mods and layouts") names the `portrait` layout entry, why it is unpinned, and `herdr-app do layout.switch --name portrait` next to the `right` command; `GLOSSARY.md` **Row** no longer says "side by side"; new term **Shown layout**.
- Comments and printed text that say a row grows "right" or "in the next column" become direction-neutral ("after the row's last live pane, in the layout's direction"): `panes.rb` (`Panes#open` doc, `space_anchors` comment), `herdr-app/.config/herdr-app/scripts/hand-off-plan.sh` (header, `position=`), `start-review.sh` (header, line 51 comment), `open-pr-dash.sh` (header, the `echo` at line 46).
- The PR body lists Etienne's switch-over steps.

## Out of scope

- Retiring `right`, `herdr-right-sidebar-layout`, the `layout:right` keys, the `layouts.right` settings block and the agents list (herdr-app's built-in `agents` mod, shown only by `right`). A later plan does this after plan 3 (`landscape`) ships.
- Plan 2 (folder bar) and plan 3 (`landscape` layout and switch key), in the herdr-portrait-layout repository.
- A pin for herdr-portrait-layout: a later change adds `@0.1.x` once its PR #2 (release-on-merge) has tagged a release.
- `cmd-d` and `; v` (`f13 v`): they stay explicit right splits. `cmd-shift-d`, `f13 -` and `f13 w n` already split down.
- `space-folders` stays installed through `HERDR_APP_MODS`.
- The `add-zsh-hook: function definition file not found` noise from `zsh/.config/zsh/paths.zsh`: a separate branch.
- Removing the hand-made links and running task 55 on Etienne's machine.
- Any change to how a failing `herdr-app status` call is handled: it refuses an open today (the focus check reads it), and it still does.

## Acceptance criteria

- A fresh install gets the portrait layout: task 55 clones herdr-portrait-layout and links `layouts/portrait.json`, `mods/folder-bar`, `mods/pane-header` and `mods/tabs-bottom` into the herdr-app home, next to the `right` layout.
- In `portrait`, `; f` opens the yazi column under the focused pane, `; g` opens lazygit under it and `; i` opens the issues pane under it; in `right`, all three still open to the right.
- In `portrait`, the review terminal of a change opens under the last stage terminal of its row.
- In `portrait`, `open-pr-dash` opens gh-dash under the last pane of the change's row.
- In `portrait`, a plan hand-off and `worktree-pane open` still make a change space; when herdr-app makes none, they open under the coordinator, as they do today in every layout.
- In `right` (or `main`), stage terminals keep today's directions: a row grows to the right; a new row and a worktree terminal open down.
- When the status answer names no layout, a hand-off opens its terminal in today's direction.

## Flagged concerns

- The interview agreed "when `herdr-app status` fails, keep today's directions". The code shows a failing status call already refuses every open, because the focus check reads it first. Chosen side: keep that refusal; the fallback covers a status answer that names no layout. The layout lookup adds no new way for a hand-off to fail.

## Decisions

- Split plan 4: install `portrait` and make new panes follow the layout now; retiring `right`, `herdr-right-sidebar-layout`, its `layout:right` keys and the agents list waits for a later plan after plan 3 (`landscape`) ships — the laptop keeps a right-bar layout until `landscape` exists.
- New panes "follow the layout!": down in `portrait`, right in the right-bar layout; covers `; f`, `; g`, `; i` and the `herdr-app-pane` stage terminals — agreed in the project brainstorm.
- `cmd-d` and `; v` stay explicit right splits — proposed by Claude in the project brainstorm, not objected to.
- Start plan 4 before plans 2 and 3 ship — Etienne asked for it on 2026-12-20.
- Keys use a `layout:portrait` section; `panes.rb` asks `herdr-app status` for the shown layout — herdr-app already resolves keys per layout, so only `panes.rb` needs code.
- In `portrait` every `herdr-app-pane` placement opens down, the new row and the worktree terminal included (this replaces the brainstorm's "a new row goes right") — the portrait panes area has no room for a second column.
- A missing layout keeps today's directions — a stage hand-off must not fail on a layout lookup. (See Flagged concerns for a failing status call.)
- Follow main until herdr-portrait-layout has a release tag, then pin it in a later change — the layout still moves daily.
- Commit the `portrait` settings block (`window_strip: off`) in this change, without `space_marks` — the layout and its setting belong together.
- Etienne swaps the hand-made links after merge; the delivery verifies task 55 in a temporary HOME — a link into a worktree broke on `/finish`.
- Delivery: autonomous, without Codex — the change is small and well bounded.
- Design A (small): `Window#layout` plus a `DOWNWARD_LAYOUTS` check in the private `Panes#direction` — the simplest rule in the place that already holds it.

## Open questions

None.

## Design

### Domain terms

- **Layout entry**, **Pin**, **Row**, **Stage terminal**, **Change space**: as `GLOSSARY.md` defines them.
- **Shown layout** (new): the layout the herdr-app window shows now, as `herdr-app status` names it under `"layout"`, such as `portrait`.
- **Downward layout** (code term, `Panes::DOWNWARD_LAYOUTS`): a shown layout in which every placement opens down. Today only `portrait`.
- **Row** (changed): "the stage terminals of one change, next to each other in its change space…" in place of "side by side".

### Diagrams

```mermaid
classDiagram
  class Panes {
    DOWNWARD_LAYOUTS
    +open(cwd, command, row, placement, focus) String?
    -direction(placement) String
  }
  class Window {
    +focused() String?
    +layout() String?
    +split(anchor, direction, argv, folder) Hash
  }
  class CommandLine {
    +json(command) untyped
  }
  Panes --> Window : asks layout, splits
  Window --> CommandLine : herdr-app status, herdr-app do
```

```mermaid
sequenceDiagram
  participant P as Panes
  participant W as Window
  participant C as CommandLine
  P->>P: direction(:column)
  P->>W: layout
  W->>C: json("herdr-app", "status")
  C-->>W: {"focused_pane": "p..", "layout": "portrait"}
  W-->>P: "portrait"
  P->>W: split(anchor, "down", argv, folder)
```

### Signatures

`HerdrAppPane::Window` — the herdr-app window and its core, as Panes sees them. One new public method:

```ruby
# The name of the layout the window shows, or nil when herdr-app status names none.
#: -> String?
def layout
  @command_line.json("herdr-app", "status")["layout"]
end
```

`HerdrAppPane::Panes` — opens and closes the panes of rows and change spaces. Public interface unchanged. New constant and changed private method:

```ruby
# Layouts in which every placement opens down.
DOWNWARD_LAYOUTS = %w[portrait].freeze

# Down for a new row or a worktree terminal, and for every placement in a downward layout; else right.
#: (Symbol placement) -> String
def direction(placement)
  return "down" if %i[new_row worktree].include?(placement)

  DOWNWARD_LAYOUTS.include?(@window.layout) ? "down" : "right"
end
```

No rescue: `CommandLine#json` raises `HerdrAppPane::Refusal` on a failed call, and the focus check in `Panes#split` already refuses on that same call today.

Not checked: the dotfiles repository has no Steepfile; signatures stay inline `#:` comments.

### Complexity

- `new_row` and `worktree`: no extra herdr-app call (the guard returns first).
- `column` and `unlisted`: one extra `herdr-app status` per `Panes#open` that splits, whatever the row size; `direction` runs once before `split_first` loops over anchors. A local socket call.
- An open that makes a new space (`open_made`) does not call `direction`.

### Invariants

- In a downward layout every `herdr-app-pane` split opens down. Enforced in `Panes#direction`. (`cmd-d` and `f13 v` stay right splits on purpose; they do not go through `herdr-app-pane`.)
- The only new behaviour is for `column` and `unlisted`: `new_row` and `worktree` already open down in every layout, and normally make a change space without a split (`open_made`). Their portrait tests are regression guards.
- With another layout, or none, `column` and `unlisted` open right and `new_row` and `worktree` open down. Enforced in `Panes#direction`; the existing direction assertions in `test/herdr_app_panes_test.rb` run with no layout and keep proving it.
- The layout lookup adds no new failure: it reads the same `herdr-app status` the focus check already depends on. Enforced by `Window#layout` having no failure path of its own.

### Alternatives

- **A (chosen): `Window#layout` + `DOWNWARD_LAYOUTS` in `Panes#direction`.** About five changed lines, two new names; one extra local status call per column or unlisted open.
- **B (rejected): a `ShownLayout` class in its own file maps a placement to a direction; `Window#split` takes the placement and reads status once.** Zero extra calls and a shorter Panes, but a new file, changed `split`/`split_first` signatures in two classes and two changed Window tests, for a two-line rule.
- **C (rejected in the interview): one `herdr-app-split` script that both keys and `panes.rb` call.** One place names the downward layouts, but the keys gain a script hop, and herdr-app already resolves keys per layout.

## Design decisions

- `DOWNWARD_LAYOUTS` is a constant, not a bare literal, so plan 3 or a later layout adds one name in one place. The `layout:portrait` key section is the second place that names `portrait`, and `yazi/.config/yazi/bin/markdown-pane` on the open `yazi-markdown-herdr-viewer` branch is a third; that duplication is accepted (keys are config, herdr-app resolves them; the yazi script lives in another package and runs without `panes.rb`). `test/herdr_app_keys_test.rb` pins the keys section to the global entries so the two cannot drift.
- `unlisted` follows `column` (it shares today's "right" branch), so it opens down in portrait too.

## Integration points

- herdr-app `keys.json` section resolution: `layout:<name>` wins over `global` while `layouts/<name>.json` shows (herdr-app `AGENTS.md`, "Keys").
- `herdr-app status` JSON: `"layout"` holds the shown layout's name as a String (checked live on 2026-12-20: `"layout": "portrait"`).
- Task 55 and `install/utils.sh` `install_herdr_app_layouts`: unchanged code, new entry.
- `hand-off-plan`, `start-review`, `open-pr-dash`, `worktree-pane` reach `panes.rb` through `herdr-app-pane open`.

## Files that change

- `packages.conf` — add the `portrait` layout entry.
- `herdr-app/.config/herdr-app/keys.json` — new `layout:portrait` section with `f13 f`, `f13 g`, `f13 i` splitting down.
- `herdr-app/.config/herdr-app/settings.json` — `layouts.portrait` block, `window_strip: off`.
- `herdr-app/.local/share/herdr-app-pane/panes.rb` — `Window#layout`, `Panes::DOWNWARD_LAYOUTS`, `Panes#direction`; direction-neutral `Panes#open` doc and `space_anchors` comment.
- `herdr-app/.config/herdr-app/scripts/hand-off-plan.sh`, `start-review.sh`, `open-pr-dash.sh` — direction-neutral comments and printed text.
- `test/herdr_app_harness.rb` — the fake `herdr-app status` also answers `"layout" => state["layout"]`; its header comment names the key.
- `test/herdr_app_window_test.rb` — `Window#layout` tests.
- `test/herdr_app_panes_test.rb` — portrait direction tests.
- `test/herdr_app_pane_cli_test.rb` — portrait integration test (one column open).
- `test/herdr_app_keys_test.rb` — `all_actions`, `all_keys` and the prefix check also read `layout:*` sections; a test that `layout:portrait` mirrors the global `f13 f/g/i` with `direction: down`.
- `test/herdr_app_mods_install_test.rb` — `make_upstream` also makes a bare herdr-portrait-layout; `test_the_task_clones_and_links_a_missing_mod` expects three more `herdr-app check` calls (`folder-bar`, `pane-header`, `tabs-bottom`); the `HERDR_APP_LAYOUTS` assertion lists both entries; a test that a fresh install links the portrait layout.
- `agents/.agents/skills/dotfiles-maintenance/references/herdr-app-cores.md` — names the portrait layout entry, why it is unpinned, and the `layout.switch --name portrait` command.
- `GLOSSARY.md` — **Row** wording; **Shown layout**.

## Order of work

1. Write `test_open_in_the_portrait_layout_splits_down` in `test/herdr_app_pane_cli_test.rb` (with the harness status change): one column open with `world["layout"] = "portrait"`, modelled on `test_open_prints_the_terminal_address`, asserting `[p10 down]`. Run it, watch it fail on `right`.
2. Add `Window#layout` with its unit tests; then `DOWNWARD_LAYOUTS` and the new `Panes#direction` with the panes tests. Run the narrow files, then `bin/test`.
3. Make the `panes.rb` comments and the three scripts' comments and printed text direction-neutral.
4. Add the `portrait` entry to `packages.conf`, extend `make_upstream`, add the three checks to `test_the_task_clones_and_links_a_missing_mod`, update the `HERDR_APP_LAYOUTS` assertion, add the fresh-install test. Run `bin/test test/herdr_app_mods_install_test.rb`.
5. Extend `test/herdr_app_keys_test.rb` to read `layout:*` sections and add the mirror test; watch it fail. Add the `layout:portrait` section to `keys.json`; run `bin/test test/herdr_app_keys_test.rb`. Add the `layouts.portrait` block to `settings.json`; check it parses.
6. Update `herdr-app-cores.md` and `GLOSSARY.md`.
7. Run `bin/test`, `rubocop`, `shellcheck`, `yamllint`, markdownlint (`lefthook run pre-commit --all-files`).
8. Record evidence; write the switch-over steps for the PR body, in this order: `herdr-app do layout.switch --name right` (so the window does not show a layout whose file is about to go); `trash ~/.config/herdr-app/layouts/portrait.json ~/.config/herdr-app/mods/{folder-bar,pane-header,tabs-bottom}`; from the main checkout on main `./install/tasks/55_install_herdr_app_mods.sh`; restart herdr-app from a plain terminal; `herdr-app do layout.switch --name portrait`.

## Risks

- Rebase conflict with the open `yazi-markdown-herdr-viewer` branch in `packages.conf`, `test/herdr_app_mods_install_test.rb`, `GLOSSARY.md` and `herdr-app-cores.md`; whichever lands second resolves them.
- An unpinned layout pulls every push to herdr-portrait-layout main on the next install run; accepted until a release tag exists.
- If herdr-app renames the `"layout"` status key, `Window#layout` answers nil and panes fall back to today's directions: a silent degrade, not a failure.
- `keys.json` is a whole-file user override: a typo breaks every key. `test/herdr_app_keys_test.rb` parses it and guards the new section.
- The task 55 link guard refuses until Etienne trashes the four hand-made links; the PR body says so first.

## Proof

- A fresh install gets the portrait layout → `test/herdr_app_mods_install_test.rb` `test_a_fresh_install_links_the_portrait_layout`
- `packages.conf` lists both layout entries → `test/herdr_app_mods_install_test.rb` `test_packages_conf_defines_herdr_app_layouts`
- `; f`, `; g`, `; i` open down in portrait, right in `right` → `test/herdr_app_keys_test.rb` `test_portrait_layout_splits_the_follow_keys_down`; plus a live check in a throwaway change space of the running core (memory: herdr-app live check in default core) only if Etienne allows it, else recorded as a limitation.
- A portrait key section passes the same guards as `global` → `test/herdr_app_keys_test.rb` `test_object_bindings_name_real_commands_and_arguments` and `test_no_key_is_both_a_binding_and_a_prefix`, now reading `layout:*` sections.
- In portrait a stage terminal opens down, through the CLI → `test/herdr_app_pane_cli_test.rb` `test_open_in_the_portrait_layout_splits_down`
- In portrait the review terminal opens under the row end → `test/herdr_app_panes_test.rb` `test_open_in_portrait_opens_a_row_stage_down_beside_its_last_pane`
- In portrait `open-pr-dash` (`unlisted`) opens down → `test/herdr_app_panes_test.rb` `test_open_in_portrait_opens_an_unlisted_pane_down`
- In portrait a plan hand-off and a worktree terminal still open down when no change space can be made (regression guard) → `test/herdr_app_panes_test.rb` `test_open_in_portrait_opens_a_new_row_and_a_worktree_terminal_down`, with `refuse_space_new` set
- In `right` or `main` today's directions hold → `test/herdr_app_panes_test.rb` `test_open_in_another_layout_keeps_a_column_pane_right`, plus the existing direction assertions (no layout set)
- No layout named → today's direction → `test/herdr_app_window_test.rb` `test_layout_is_nil_when_status_names_none` and the existing panes tests
- Query count: a `new_row` open makes no extra `herdr-app status` call → existing `test/herdr_app_panes_test.rb` `test_open_without_focus_makes_the_same_window_calls`
- Query count: a column open makes exactly one more `herdr-app status` call than before → `test/herdr_app_panes_test.rb` `test_open_a_column_pane_asks_the_layout_once`
- Invariant: every `herdr-app-pane` split in a downward layout opens down, enforced by `Panes#direction` → `test/herdr_app_panes_test.rb` `test_open_in_portrait_opens_a_column_pane_down`
- Settings parses → check: `ruby -rjson -e 'JSON.parse(File.read(ARGV[0]))' herdr-app/.config/herdr-app/settings.json`

Per changed file, the unit tests expected, named as behaviour:
- `panes.rb` `Window`: `test_layout_names_the_shown_layout`, `test_layout_is_nil_when_status_names_none`.
- `panes.rb` `Panes`: `test_open_in_portrait_opens_a_column_pane_down`, `test_open_in_portrait_opens_a_row_stage_down_beside_its_last_pane`, `test_open_in_portrait_opens_an_unlisted_pane_down`, `test_open_in_portrait_opens_a_new_row_and_a_worktree_terminal_down`, `test_open_in_another_layout_keeps_a_column_pane_right` (`"landscape"`), `test_open_a_column_pane_asks_the_layout_once`.
- `keys.json` (config, guarded by the existing keys test file): `test_portrait_layout_splits_the_follow_keys_down`.

Test setup: the existing harness world; set `world["layout"]` to `"portrait"`, `"landscape"` or leave it unset; `refuse_space_new` for the no-space fallback. The install test adds one bare repository with `layouts/portrait.json` and three `mods/*/mod.json` files.

---
Domain skills applied: software-design, object-oriented-design, ruby-style, glossary, dotfiles-maintenance.

## Critique

### Round 1 (claude -p --model opus)

- The acceptance criterion for a plan hand-off and `worktree-pane open` described no change, because both normally make a change space and already split down in the no-space fallback → fixed (criterion restated as "still make a change space; when none, open under the coordinator, as today"; their portrait tests are marked regression guards; an invariant names `column` and `unlisted` as the only new behaviour)
- The CLI test could not prove that a new row and a worktree terminal open down, since `--worktree` sends `space.new` and `--new-row` already splits down → fixed (the CLI test is one column open asserting `[p10 down]`; new row and worktree stay in unit tests with `refuse_space_new`)
- `test/herdr_app_keys_test.rb` exists and its guards read only `global` and `terminal`, so the new `layout:portrait` objects would go unchecked → fixed (the guards read `layout:*` sections; a mirror test pins `layout:portrait` to the global `f13 f/g/i` with `direction: down`; the one-off `ruby -e` key check is gone)
- `test_the_task_clones_and_links_a_missing_mod` asserts the exact `herdr-app check` calls and breaks with three more mods → fixed (listed in Files that change and in step 4)
- The `yazi-markdown-herdr-viewer` conflict was named wrongly: that branch does not touch `panes.rb`, but it edits `packages.conf`, the install test, `GLOSSARY.md` and `herdr-app-cores.md`, and its `markdown-pane` names `portrait` a third time → fixed (Constraints, Risks and Design decisions name those files and the third place)
- The Problem said the portrait panes area is "wide and short"; on a portrait monitor it is tall and narrow → fixed (Problem wording)
- Comments and printed text in `panes.rb`, `hand-off-plan.sh`, `start-review.sh` and `open-pr-dash.sh` say "right" or "next column", and `open-pr-dash` was missing from affected systems → fixed (In scope, Files that change, step 3, a new `open-pr-dash` criterion and test)
- The invariant "every split opens down" claimed too much, since `cmd-d` and `f13 v` stay right → fixed (now "every `herdr-app-pane` split")
- `test_open_a_new_row_asks_no_layout` duplicated `test_open_without_focus_makes_the_same_window_calls`, and the column call count was unproven → fixed (the existing test proves the new-row count; `test_open_a_column_pane_asks_the_layout_once` proves exactly one more status call)
- `window_strip: off` would apply on every machine in windowed mode → dismissed: the block is `layouts.portrait`, so it applies only while `portrait` shows; the laptop shows `right`, and Etienne chose to commit the block in the interview
- Trashing `portrait.json` while the window shows it can drop the window to another layout or an error → fixed (switch-over steps switch to `right` first and back to `portrait` last; `herdr-app-cores.md` gains the portrait switch command)
