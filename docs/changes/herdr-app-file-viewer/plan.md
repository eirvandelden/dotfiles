# Plan: herdr-app files split on yazi

Author: Etienne van Delden de la Haije. Status: accepted (2026-12-02). Type: feature. Delivery: autonomous. Codex review: no.

## Problem

In herdr-app, Etienne cannot browse the files of the worktree an agent works in with the keyboard and read them comfortably. The built-in `files` mod (`; f` toggles its side panel, `; shift-f` opens it as a tab) is not good enough for this. The tab bar also shows Files and Changes buttons for those built-in panels, which he no longer wants.

## Proposed outcome

`; f` splits a pane to the right, the same way `; g` opens lazygit, with yazi at the focused pane's folder, showing only the folder list. Enter on a markdown file reads it in glow, full pane, wrapped to the pane width. Enter on any other text file opens it in `$EDITOR`. `; shift-f` opens a normal yazi, with its preview column, in a new tab named Files. The tab bar has no Files or Changes buttons and the right-hand panel is gone.

## Affected users and systems

- Etienne, in herdr-app on every machine that stows these dotfiles.
- herdr-app config: `keys.json`, `layouts/right.json`, the own `tabs-right` mod.
- A new stow package `yazi` (`~/.config/yazi/yazi.toml`, `~/.local/bin/yazi-column`), so every yazi Etienne starts by hand gets the same settings.
- `packages.conf` (`STOW` and `BREW`) and the package list in `CLAUDE.md`.

## Constraints

- Opens quickly; keyboard only.
- Content wraps to the pane width; no horizontal scrolling, for code and markdown both.
- Installed tools only: yazi, glow, `$EDITOR`. No yazi plugin, no new dependency. Adding `yazi` to `BREW` is approved (it is already installed here).
- Approved permission: the new stow package `yazi` (rule 12), granted in the interview. Etienne runs `stow -t "$HOME" yazi` (and restows `herdr-app`) himself after the merge, from the main checkout.
- The split starts where `; g` starts: the focused pane's folder. Agent panes already spawn in their worktree (commit `0e679ca4`), so no worktree lookup and no clash or geometry logic.

## In scope

- `; f`: `pane.split` right, argv `["yazi-column"]`.
- `; shift-f`: `tab.new` named Files, argv `["yazi"]`.
- New package `yazi`: `yazi/.config/yazi/yazi.toml` (shared settings) and `yazi/.local/bin/yazi-column` (one-column launcher).
- Shared settings: `[mgr] show_hidden = true`; `[preview] wrap = "yes"`; a `glow` opener (`glow -p -w 0 %s1`, `block = true`) prepended for `*.md`; no `ratio` key. `-w 0` overrides the `width: 80` in Etienne's `glow.yml`, so glow measures the pane.
- Remove the Files and Changes buttons and the per-space panel memory from `herdr-app/.config/herdr-app/mods/tabs-right/main.js`.
- Remove the `panel` column (`panel-body`, `files`, `changes`) from `herdr-app/.config/herdr-app/layouts/right.json`.
- `packages.conf`: `yazi` in `STOW` and in `BREW`. `CLAUDE.md`: `yazi` in the package list.
- Reword the comments and the one test name that still say the Files and Changes panels follow a pane's folder.
- Glossary terms agreed below.
- Blank the h1 to h6 heading prefixes in `glow/Library/Preferences/glow/solunized.json`.

## Out of scope

- A changed-files filter or git status in yazi.
- Any yazi plugin, previewer or `init.lua`; rendered markdown in the preview column.
- The Rex viewer and the herdr TUI `worktree-viewer`.
- Running `stow`, and clearing herdr-app's saved state (`view.json`, the old `localStorage` key `panels`).
- `STOW_SHARED` for `yazi` (only needed once `ya pkg` writes plugins).

## Acceptance criteria

- In an agent pane whose folder is a worktree, `; f` opens a pane to the right running yazi at that worktree, with one column: no parent column, no preview column.
- `; shift-f` opens a tab named Files running yazi with its parent, current and preview columns.
- In either, `.config` and `.github` show without pressing `.`.
- Enter on `plan.md` shows it rendered by glow, filling the pane, each line wrapped inside the pane width; `q` returns to yazi.
- Enter on `keys.json` opens it in `$EDITOR`.
- In the Files tab, a line longer than the preview column wraps in the preview.
- `q` in the `; f` split closes that pane, as quitting lazygit does for `; g`.
- The tab bar shows the tabs, `+` and the window buttons, and no Files or Changes button; the `right` layout has no right-hand panel to open. herdr-app's own other layouts (`main` and the rest) keep theirs.
- A fresh machine running `install.sh` installs yazi and stows the `yazi` package.

## Decisions

- Target is herdr-app only; `; f` opens the files split like `; g` does for lazygit — agreed in the brainstorm.
- The files split replaces the built-in `files` mod; Etienne finds it not good enough — agreed in the brainstorm.
- The Files and Changes buttons in the herdr-app tab bar are disabled — added by Etienne after the brainstorm, relayed by the coordinator.
- Build on yazi (installed) — only yazi gives a real navigable file tree, a hard constraint.
- Disable the buttons by removing them and the per-space panel memory from the own `tabs-right` mod, and the `panel` column from `layouts/right.json` — tracked in git, survives a fresh machine; the only built-in switch, shared `workspace.panels`, lives in untracked `shared.json`.
- The changed-files filter is out of scope for now — yazi cannot filter its tree by git status, and a flat list was not wanted.
- The `; f` split shows only the folder list (ratio `[0, 1, 0]`), no preview column — Etienne reads a file by opening it. This replaced an earlier choice of `[0, 1, 2]`.
- Enter on a markdown file opens glow's pager, full pane — Etienne's idea; config only, no previewer plugin.
- Enter on any other text file opens it in `$EDITOR` — Etienne wants to edit code, not only read it.
- Show hidden files by default — the dotfiles repository is mostly hidden folders.
- The yazi settings apply to every yazi, in a new `yazi` stow package — Etienne approved the new package (rule 12).
- A normal yazi, by hand or in the `; shift-f` tab, keeps the preview column; only the `; f` split is one column — Etienne's note on the config choice.
- `; shift-f` opens yazi in a new tab named Files, mirroring `; shift-g` — Etienne wants to keep the open-in-tab behaviour.
- Add `yazi` to `BREW` in `packages.conf` — `; f` breaks on a fresh machine without it.
- Generate the one-column config per run with a `yazi-column` launcher — Etienne chose it at the design gate over a second, duplicated config file; settings live once.
- Delivery autonomous, no Codex review — chosen in the interview; the change is mostly config.
- After the first live look (2026-12-02), glow headings drop their `#` prefixes: the h1 to h6 `prefix` keys in `glow/Library/Preferences/glow/solunized.json` become empty — Etienne wants markdown rendered as the old herdr file viewer showed it, with no `#`, `*`, `-` or `_` markers. The style is a committed copy of a generated solunized file, so the same change belongs upstream in solunized before its next sync.
- The herdr-app checks (`; f` opening the split at the focused pane's worktree, `q` closing that pane, the `; shift-f` Files tab, the tab bar without Files and Changes buttons) run after merge, by Etienne, once `yazi` is stowed and `herdr-app` restowed from main — agents may not start an hc core or a herdr-app sandbox window. This replaces the hard gate of order of work step 3 and the matching sandbox checks in Proof; the yazi side runs before the PR in hc terminals.

## Open questions

None.

## Design

### Domain terms

New, to add to `GLOSSARY.md` on acceptance:

- **Files split** — the pane `; f` opens to the right of the focused pane, running `yazi-column`: yazi with only the current column. Avoid: viewer, file viewer, panel.
- **Files tab** — the tab named Files that `; shift-f` opens, running plain `yazi` with the shared yazi config.
- **Shared yazi config** — `~/.config/yazi/` from the `yazi` stow package, or `$YAZI_CONFIG_HOME` when set; the one place that holds yazi settings.
- **Column config** — the temporary yazi config folder `yazi-column` builds for one run: links to every entry of the shared yazi config except `yazi.toml`, plus that `yazi.toml` with `ratio = [0, 1, 0]` added to its `[mgr]` table. It exists only while yazi runs.

"Viewer" stays the glossary term for the Rex layer; this change does not use it.

### Diagrams

Before:

```mermaid
classDiagram
  class keys_json { "; f": layout.toggle:panel; "; shift-f": tab.new mod files; "; g": pane.split argv lazygit }
  class right_json { work-body: main block + panel column (panel-body: files, changes) }
  class tabs_right_main_js { render(): tabs, "+", Files/Changes buttons; syncPanel(): panel memory per space }
  keys_json --> right_json : toggles panel
  tabs_right_main_js --> right_json : layout.show / hide / select panel
```

After:

```mermaid
classDiagram
  class keys_json { "; f": pane.split right argv yazi-column; "; shift-f": tab.new Files argv yazi; "; g": pane.split argv lazygit }
  class right_json { work-body: main block only }
  class tabs_right_main_js { render(): tabs, "+", window buttons }
  class yazi_column { builds column config, runs yazi, removes it }
  class shared_yazi_toml { mgr show_hidden; preview wrap; opener glow; open prepend_rules *.md }
  keys_json --> yazi_column : "; f"
  keys_json --> shared_yazi_toml : "; shift-f" yazi reads
  yazi_column --> shared_yazi_toml : reads once per run
```

```mermaid
sequenceDiagram
  participant H as herdr-app
  participant L as yazi-column
  participant Y as yazi
  H ->> L : "; f": pane.split right, focused pane's folder
  L ->> L : mktemp -d; link entries; yazi.toml + ratio line
  L ->> Y : YAZI_CONFIG_HOME=<column config> yazi "$@"
  Y -->> L : exit status
  L ->> L : rm -rf column config (EXIT trap)
  L -->> H : same status; the pane closes
```

### Signatures

`yazi/.local/bin/yazi-column` (new, POSIX `sh`, about 20 lines): runs yazi with only the current column, from the shared yazi config.

- Usage: `yazi-column [yazi arguments...]`; passes every argument to `yazi` unchanged and exits with yazi's status.
- Shared folder: `${YAZI_CONFIG_HOME:-${XDG_CONFIG_HOME:-$HOME/.config}/yazi}`.
- `dir=$(mktemp -d "${TMPDIR:-/tmp}/yazi-column.XXXXXX")`; `trap 'rm -rf "$dir"' EXIT`; HUP, INT and TERM exit 129, 130 and 143, so the EXIT trap runs when the pane closes.
- Links each entry of the shared folder except `yazi.toml` into `$dir`; an empty glob links nothing.
- Writes `$dir/yazi.toml`: the shared file with `ratio = [0, 1, 0]` on the line after its `[mgr]` header, or a new `[mgr]` table with that line when the file has none or is missing (one awk pass). A `ratio` line already inside the `[mgr]` table (an alternate `$YAZI_CONFIG_HOME` may hold one) is dropped, so the result never holds two `ratio` keys.
- Runs `YAZI_CONFIG_HOME="$dir" yazi "$@"` without `exec`, so the trap runs.

`yazi/.config/yazi/yazi.toml` (new): `[mgr] show_hidden = true`; `[preview] wrap = "yes"`; `[[opener.glow]] run = "glow -p -w 0 %s1"`, `block = true`, `desc = "Read with glow"`; `[[open.prepend_rules]] url = "*.md"`, `use = "glow"`. No `ratio`. `[mgr]` is written as one table header.

`herdr-app/.config/herdr-app/keys.json`, `global`:

- `"; f"` → `{"command": "pane.split", "args": {"direction": "right", "argv": ["yazi-column"]}}`
- `"; shift-f"` → `{"command": "tab.new", "args": {"name": "Files", "argv": ["yazi"]}}`

`herdr-app/.config/herdr-app/mods/tabs-right/main.js`: `Tabs#init()` keeps `pressed`, `scroll`, `swipe`; `Tabs#render()` draws the tabs, `+` and the window buttons. Removed: the `this.panels` lines in `init()`, `syncPanel()`, the `panel`/`body`/`enabled`/`panelButton` lines in `render()`, the two `.when(enabled.includes(...))` lines, and the unused `shared` import.

Not checked: the change adds no Ruby production code; the new Ruby test methods carry `#: () -> void`.

### Complexity

- `; f`: one `mktemp`, one link per shared entry (1 to 5), one awk pass over about 10 lines, one `rm -rf` on exit — a few milliseconds before yazi starts.
- `; shift-f`: plain `yazi`, no new path.
- `tabs-right` `render()`: cheaper; two `find` walks, a `shared()` read and `localStorage` writes are gone.
- No queries.

### Invariants

- Every yazi setting lives only in `yazi/.config/yazi/yazi.toml`; `yazi-column` adds exactly one line. Enforced by reading the shared file on each run.
- The shared config sets no `ratio`, so the Files tab and a hand-started yazi keep `[1, 4, 3]`, and the column config never holds a duplicate key.
- The column config holds exactly one `[mgr]` table and exactly one `ratio` key, `[0, 1, 0]`.
- The column config exists only while yazi runs. Enforced by the EXIT and signal traps.
- `yazi-column` passes its arguments and yazi's exit status through unchanged.
- `tabs-right` reads and writes no panel state; `right.json` has no `panel` node.

### Alternatives

- **Second config folder** (`~/.config/yazi/split/yazi.toml`, `; f` as `sh -c 'YAZI_CONFIG_HOME=… exec yazi'`, a drift test): no own script, but every setting written twice. Rejected by Etienne at the design gate in favour of one source.
- **`init.lua` switch on an environment variable** (override `Tab.layout`): no temp files, but an undocumented Lua API that CI cannot test. Rejected.
- **Inline `sh -c` that builds the config in `keys.json`**: the same logic hidden in JSON, untested. Rejected.

## Design decisions

- Only the `glow` opener is prepended for `*.md`; the default rules keep `$EDITOR` for other text, so no `[open] rules` rewrite.
- `yazi` stays out of `STOW_SHARED`: nothing else writes into `~/.config/yazi` today.
- The false comments at `herdr-app/.config/herdr-app/scripts/hand-off-plan.sh:10` and `herdr-app/.local/share/herdr-app-pane/panes.rb:161` change to "a `; f` or `; g` split starts there", and `test_open_spawns_the_terminal_in_the_folder_so_the_panels_follow_it` in `test/herdr_app_panes_test.rb` becomes `..._so_splits_start_there`. They describe panels this change removes.

## Integration points

- herdr-app `pane.split` / `tab.new` with `argv`, run in Etienne's interactive shell (PATH holds `~/.local/bin` via `zsh/.config/zsh/paths.zsh`).
- yazi 26.9.1 config (`[mgr]`, `[preview]`, `[opener]`, `[open] prepend_rules`, `YAZI_CONFIG_HOME`).
- glow 3.0.0 (`-p` pager); `$EDITOR`.
- `install.sh` reading `packages.conf`; GNU Stow.

## Files that change

- `yazi/.config/yazi/yazi.toml` — new: shared yazi settings.
- `yazi/.local/bin/yazi-column` — new: one-column launcher.
- `test/yazi_column_test.rb` — new: launcher and shared-config tests.
- `herdr-app/.config/herdr-app/keys.json` — `; f` and `; shift-f`.
- `test/herdr_app_keys_test.rb` — `LEADER_MAP` rows for `; f` and `; shift-f`.
- `herdr-app/.config/herdr-app/layouts/right.json` — remove the `panel` column.
- `herdr-app/.config/herdr-app/mods/tabs-right/main.js` — remove the buttons, the panel memory and the `shared` import.
- `test/herdr_app_look_test.rb` — new tests for the layout and the mod; `cloned_main(shipped)` also strips the shipped panel code (a frozen `SHIPPED_PANEL_CODE` list, like `SHIPPED_PADDING_TERM`), so the clone-versus-shipped test still holds on a machine with herdr-app.
- `packages.conf` — `yazi` in `BREW` (next to `lazygit`) and in `STOW`.
- `CLAUDE.md` — `yazi` in the package list.
- `herdr-app/.config/herdr-app/scripts/hand-off-plan.sh`, `herdr-app/.local/share/herdr-app-pane/panes.rb`, `test/herdr_app_panes_test.rb` — comment and test-name wording.
- `GLOSSARY.md` — the four new terms, on acceptance.
- `glow/Library/Preferences/glow/solunized.json` — empty heading prefixes; `test/glow_package_test.rb` — `test_headings_render_without_hash_prefixes`.

## Order of work

1. Write `test_the_column_config_is_the_shared_config_plus_one_ratio_line` in `test/yazi_column_test.rb`, run it, watch it fail.
2. Add `yazi/.config/yazi/yazi.toml` and `yazi/.local/bin/yazi-column`; make the launcher tests pass one by one; run `shellcheck -S warning yazi/.local/bin/yazi-column` (no `.sh` extension, so lefthook skips it).
3. Hard gate, before any herdr-app change: in a herdr-app sandbox core, bind `; f` to `yazi-column` and confirm that `q` closes the split pane, as Etienne reports `; g` does after quitting lazygit. If a shell stays open in the pane, stop and raise a `Decision needed:` line; do not improvise a fix.
4. Add `yazi` to `BREW` and `STOW` in `packages.conf` and to `CLAUDE.md`; `git add yazi/` (the stow test reads `git ls-files`, so an untracked package fails `test_every_stowed_package_has_a_tracked_folder`); run `bin/test test/stow_package_roots_test.rb`.
5. Change `; f` and `; shift-f` in `keys.json` and `LEADER_MAP`; run `bin/test test/herdr_app_keys_test.rb`.
6. Add the look tests, watch them fail, then remove the `panel` column and the `tabs-right` panel code; run `bin/test test/herdr_app_look_test.rb`.
7. Reword the comments and rename the panes test.
8. Run `bin/test` and the lefthook linters on every touched file.
9. Exercise the behaviour in a herdr-app sandbox core (see Proof) and record each check with `delivery-evidence`.

## Risks

- herdr-app's manual says agents started by `tab.new` run in an interactive shell that stays open after they exit. Etienne reports that quitting lazygit closes its `; g` pane, so a non-agent argv split closes on exit. Etienne named this the riskiest point: step 3 of the order of work proves it before any herdr-app change, and a failure escalates.
- The agreed follow-up "panel restore lag" (memory, 2026-12-02) targets the per-space panel restore that this change removes from `tabs-right`; that follow-up may become moot for the own mod.
- yazi renamed `[manager]` to `[mgr]` and `name` to `url`; a future rename would make yazi ignore the ratio or the rule silently.
- With stow folding `~/.config/yazi` into one link, a later `ya pkg add` would write into the repository; move `yazi` to `STOW_SHARED` then.
- herdr-app's saved view may still hold the old `panel` column until the layout reloads; a `layout.reset` for `right` fixes it.
- Stowing from the worktree dangles after merge (memory); Etienne stows from the main checkout.

## Proof

- `; f` opens a one-column yazi at the focused pane's worktree → `test/herdr_app_keys_test.rb` `test_the_leader_map_binds_every_row`, plus `test/yazi_column_test.rb` `test_the_column_config_is_the_shared_config_plus_one_ratio_line`, plus check: in a herdr-app sandbox core, focus a pane in a worktree, press `; f`, confirm one column at that folder.
- `; shift-f` opens a Files tab with the preview column → `test/herdr_app_keys_test.rb` `test_the_leader_map_binds_every_row`, plus `test/yazi_column_test.rb` `test_the_shared_config_leaves_the_ratio_to_yazi`, plus check: press `; shift-f` in the sandbox, confirm three columns and the tab name Files.
- Hidden files show on open → `test/yazi_column_test.rb` `test_the_shared_config_shows_hidden_files`, plus check: `.config` visible in the sandbox.
- Enter on markdown opens glow, wrapped, `q` returns → `test/yazi_column_test.rb` `test_the_shared_config_opens_markdown_in_glow` (asserts `-w 0`), plus check: Enter on a markdown file with long prose and a fenced code block, in a narrow (under 80 columns) and a wide split; no line runs past the pane edge.
- Enter on other text opens `$EDITOR` → `test/yazi_column_test.rb` `test_the_shared_config_keeps_the_default_rules_for_other_files`, plus check: Enter on `keys.json` in the sandbox.
- The Files tab wraps long preview lines → `test/yazi_column_test.rb` `test_the_shared_config_wraps_the_preview`, plus check in the sandbox.
- `q` closes the files split → check (hard gate, order of work step 3): press `q` in the sandbox split; the pane closes, as `; g` does after quitting lazygit.
- No Files or Changes button and no right-hand panel in the `right` layout → `test/herdr_app_look_test.rb` `test_the_cloned_tabs_mod_keeps_no_panel_state` and `test_the_work_body_holds_only_the_main_block`, plus check: the sandbox tab bar.
- A fresh machine installs and stows yazi → `test/yazi_column_test.rb` `test_packages_conf_installs_and_stows_yazi`, plus `test/stow_package_roots_test.rb` (existing) covering the new folder.
- Markdown headings render without `#` prefixes → `test/glow_package_test.rb` `test_headings_render_without_hash_prefixes`, plus check: glow output of `plan.md` with this style holds no line that starts with `#`.
- Invariant: the shared config holds one `[mgr]` table, enforced by the file's form → `test/yazi_column_test.rb` `test_the_shared_config_writes_mgr_as_one_table_header`.
- Invariant: the column config lives only while yazi runs, enforced by the traps → `test/yazi_column_test.rb` `test_the_column_config_is_removed_after_yazi_exits`.
- Invariant: arguments and exit status pass through → `test/yazi_column_test.rb` `test_arguments_pass_to_yazi`, `test_yazi_exit_status_passes_through`.

Per changed file, the unit tests expected:

- `yazi/.local/bin/yazi-column`: `test_the_column_config_is_the_shared_config_plus_one_ratio_line`, `test_a_shared_config_without_mgr_gets_an_mgr_table`, `test_a_missing_shared_config_still_gives_one_column`, `test_an_existing_mgr_ratio_is_replaced`, `test_yazi_column_honours_yazi_config_home`, `test_every_other_shared_entry_is_linked`, `test_arguments_pass_to_yazi`, `test_yazi_exit_status_passes_through`, `test_the_column_config_is_removed_after_yazi_exits`.
- `yazi/.config/yazi/yazi.toml`: `test_the_shared_config_leaves_the_ratio_to_yazi`, `test_the_shared_config_writes_mgr_as_one_table_header`, `test_the_shared_config_shows_hidden_files`, `test_the_shared_config_wraps_the_preview`, `test_the_shared_config_opens_markdown_in_glow`, `test_the_shared_config_keeps_the_default_rules_for_other_files`.
- `packages.conf`: `test_packages_conf_installs_and_stows_yazi`.
- `herdr-app/.config/herdr-app/keys.json`: the `LEADER_MAP` rows, through the existing keys tests.
- `herdr-app/.config/herdr-app/layouts/right.json`: `test_the_work_body_holds_only_the_main_block`.
- `herdr-app/.config/herdr-app/mods/tabs-right/main.js`: `test_the_cloned_tabs_mod_keeps_no_panel_state`; the existing clone-versus-shipped test with the panel code stripped.

Test setup: a PATH stub `yazi` that logs its arguments, copies `$YAZI_CONFIG_HOME`'s listing and its `yazi.toml` to a log, and exits with `$STUB_STATUS`; `XDG_CONFIG_HOME` points at a temp fixture. The live checks run in a herdr-app sandbox core (short `HERDR_APP_HOME`, `env -i`, stopped by pid, per the herdr-app sandbox notes), with the worktree's `yazi` package linked into the sandbox home only.

---
Domain skills applied: software-design, glossary, diagrams, dotfiles-maintenance.

## Critique

### Round 1 (Codex gpt-6.1-sol, medium)

- Resolve the pane exit behaviour before acceptance: herdr-app's manual says the interactive shell stays open after the launched program exits → dismissed: that sentence covers agents started by `tab.new`; Etienne reports that quitting lazygit closes its `; g` pane today, the same `pane.split` argv path `yazi-column` uses. Step 3 stays as a confirming hard gate and still escalates on a surprise.
- `glow -p %s1` inherits `width: 80` from Etienne's `glow.yml`, and glow 3.0.0 only measures the terminal when the width is zero → fixed (the opener runs `glow -p -w 0 %s1`; the markdown test asserts `-w 0`; the live check reads long prose and a fenced code block in a narrow and a wide split)
- The stow test reads `git ls-files`, so an untracked `yazi/` fails `test_every_stowed_package_has_a_tracked_folder` → fixed (step 4 runs `git add yazi/` before the stow test)
- An alternate `$YAZI_CONFIG_HOME` with its own `ratio` under `[mgr]` would get a duplicate key → fixed (the launcher drops an existing `[mgr]` `ratio` line; invariant and signature updated; new test `test_an_existing_mgr_ratio_is_replaced`)
- The criterion "no command or key opens a right-hand panel" exceeds the change, because herdr-app's own `main` layout keeps its panel → fixed (the criterion and its Proof line now cover the `right` layout only)
