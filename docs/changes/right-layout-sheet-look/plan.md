# Plan: Sheet look for the right layout

Author: Etienne van Delden de la Haije. Status: accepted (2026-12-07). Type: feature. Delivery: autonomous. Codex review: no.

## Problem

The personal `right` layout of herdr-app (cloned from `main` 0.1.15, sidebar on the right) draws every pane as a separate card: 8px gaps, 10px radius and a 1px border on a `canvas` frame. The shipped `main` layout (0.1.19, "sheet") draws the active tab as one rounded surface on the `chrome` background, with headers that take the color of a full-screen program. The `right` layout cannot show that one-surface look today, and its pane header always paints the theme background and a bottom line, so a full-screen program such as nvim with its own background shows a mismatched header strip.

## Proposed outcome

The `right` layout shows the active tab as one rounded sheet on `chrome`. Panes inside it are split by 1px dividers, show a 1px accent focus line, fade unselected panes slightly, and carry 32px headers that blend into the program below them. Settings > Look offers two options for the `right` layout: Sheet margin (the chrome band around the sheet) and Pane gaps (main's cards-inside-the-sheet choice). The sidebar, tabs bar, golden ratio, status row and space folders stay as they are.

## Affected users and systems

- Etienne, in the herdr-app window while the `right` layout is active.
- `herdr-app/.config/herdr-app/layouts/right.json` and a new personal mod `herdr-app/.config/herdr-app/mods/pane-right/`.
- `test/herdr_app_look_test.rb` and `test/herdr_app_package_test.rb`, which pin the layout and the package's file list.
- `settings.json` under `layouts.right` gains the saved option values when Etienne changes them (herdr-app writes them; nothing in the repo does).

## Constraints

- Reference: `~/.config/herdr-app/layouts/main.json` and `~/.config/herdr-app/AGENTS.md` (shipped, read-only). Edit only the sources under `herdr-app/.config/herdr-app/` in the dotfiles repo, never the links under `~/.config`.
- Never run `stow` (playbook rule 12). The new `pane-right` mod only appears in the live window after Etienne runs `stow -t "$HOME" herdr-app` from the main checkout after merge.
- `right.json` links to the main checkout, so the live window shows the branch only after merge.
- No new dependencies, system tools, migrations or deploy files. No permissions to pre-approve.
- No work references in this public repo.
- Herdr's own mods are read-only; a changed look needs a clone. `herdr-app do mod.clone` would write into `~/.config`, so the clone is made by hand as `mod.clone` would write it (asset paths under `mods/pane-right/`, `cloned_from: {name: "pane", version: "0.1.20"}` in `mod.json`).

## In scope

- The sheet look in `right.json`: rounded `sheet` on `chrome`, 1px dividers, accent focus line, `focus_lone: false`, `veil: 0.15`, 32px header with `program_background: true`, root background `chrome`, terminal padding [6, 18].
- A new personal mod `pane-right`: a clone of the shipped `pane` header mod that skips its own fill and picks contrasting text when the pane reports a `program_background`, and draws no bottom line. Folder only, no git branch.
- Layout option `sheet_margin` (0, 4, 8, 12; default 8): the chrome margin left of, right of and below the sheet.
- Layout option `pane_gaps` ported from main (off, 4, 8, 12; default off), without main's `panel` entries.
- Drop the 1px line under the `tabs-right` tab bar, and the root divider between the work column and the sidebar.
- Test updates for the new look, the clone and the package file list.

## Out of scope

- The Files/Changes side panel: removed on 2026-12-02 (0e900a0b); the `; f` and `; g` splits replace it, and its absence test stays.
- The `space_marks` option, `sheet-side` and any change to `space-folders`.
- Folder and branch in the header (`sheet-pane`).
- Dropping the `workspace-status` row or moving agent counts into the Agents heading.
- main's `sidebar_button` and `helpers` options.
- Any change to `tabs-right` beyond dropping the tab-bar line, and any change to `golden-ratio`, `agents`, `workspace-chrome`, themes or `keys.json`.
- Running `stow`, and the live check in the running window (done by Etienne after merge).

## Acceptance criteria

- With the `right` layout active, the active tab reads as one rounded sheet on the chrome background, with 8px of chrome to its left, right and below it, and the status row beneath.
- Two split panes inside the sheet are separated by a 1px line, not an 8px gap; the focused one shows a 1px accent line; the other one is faded slightly.
- A lone pane shows no accent line.
- Running nvim (or any full-screen program with its own background) in a pane turns that pane's header into the program's background, with readable text, and no line separates header from program.
- At a plain shell prompt the header shows the theme background, the program name and the folder, with no line beneath it.
- Settings > Look for the `right` layout lists Sheet margin and Pane gaps. Picking Sheet margin 0 puts the sheet flush against the window edges and the status row; 12 widens the chrome band to 12px.
- Picking Pane gaps 8 turns the panes inside back into 8px-spaced rounded cards on chrome; Off restores the one sheet.
- Hiding the sidebar with `cmd-b` leaves the sheet's right margin in place.
- The golden ratio still resizes the focused pane, and the tabs bar still holds the window controls.
- No line runs under the tab bar or between the work area and the sidebar; tab bar, margins and sidebar read as one chrome surface.

## Decisions

- Port the one-surface look from main 0.1.19 into `right.json`: 32px header with `program_background: true`, 1px focus border, a rounded sheet on `chrome`, replacing the 8px card gaps — brainstorm decision.
- Leave the `space_marks` option out — only `sheet-side` reads it; an option no mod reads is a dead setting, and `space-folders` stays as chosen on 2026-12-01.
- Keep the Files/Changes panel out — the 2026-12-02 removal and its test stand; nothing in `tabs-right` would open it.
- Clone `pane` as `pane-right` so `program_background` takes effect — the shipped `pane` mod paints over it.
- `pane-right` skips its fill under a program background, uses contrasting ink and drops the bottom line — header and terminal read as one surface, like main.
- Port main's terminal padding [6, 18], `veil: 0.15` and `focus_lone: false` — panes feel like main's sheet.
- Make the margins an option (Sheet margin) and port Pane gaps — Etienne asked for the margins as options.
- Type feature — it adds a mod and settings.
- Autonomous delivery, no Codex review.
- Verify with tests and `herdr-app check`; the live window check happens after merge and stow — `right.json` and the new mod are not live before then.
- Mirror main fully: main's key order, `cloned_from` main 0.1.19, tests against shipped `main.json` with a mirror-edit list — re-syncs with main become a diff.
- Remove the line under the `tabs-right` tab bar — tab bar and sheet margin read as one chrome surface, like main.
- Remove the root divider between work column and sidebar — one chrome surface, like main.

## Open questions

None.

## Design

### Domain terms

- **Sheet** (new): the rounded `sheet` row in the `background` color that holds the tab block, on `chrome`. Avoid: card, frame.
- **Sheet margin** (new): the childless rows `sheet-left-margin`, `sheet-right-margin` and `work-bottom` that show `chrome` around the sheet; set by the `sheet_margin` option. Avoid: gutter, padding.
- **Program ink** (new): the black-or-white header text that `programInk` mixes against a pane's `program_background`.
- **Mirror edit** (new): one listed difference between `right.json` and shipped `main.json` 0.1.19; the look test applies the list to compare both files.
- "Panel" stays reserved for herdr-app's side panel (glossary, **Files split**); this change has none. Write the layout node type as `row` in backticks; **Row** is a glossary term for stage panes.

### Diagrams

```mermaid
classDiagram
  class root["root (row, bg chrome, no divider)"]
  class work["work (column)"]
  class tabs["tabs: tabs-right 42px, no bottom line"]
  class work_body["work-body (row)"]
  class left["sheet-left-margin 8px"]
  class sheet["sheet (row, bg background, corners 11 on chrome)"]
  class main["main (tab block, bg border)"]
  class right["sheet-right-margin 8px"]
  class bottom["work-bottom 8px"]
  class status["status: workspace-status 28px"]
  class golden["golden-ratio 0px"]
  class sidebar["sidebar (unchanged)"]
  class pane_right["pane-right header 32px"]
  root *-- work
  root *-- sidebar
  work *-- tabs
  work *-- work_body
  work *-- bottom
  work *-- status
  work *-- golden
  work_body *-- left
  work_body *-- sheet
  work_body *-- right
  sheet *-- main
  main --> pane_right : draws each header
```

```mermaid
classDiagram
  class pane_gaps["option pane_gaps"]
  class sheet_margin["option sheet_margin"]
  class sheet["sheet"]
  class main["main"]
  class margins["sheet-left-margin, sheet-right-margin, work-bottom"]
  pane_gaps --> sheet : background, corners, gap, divider
  pane_gaps --> main : background, content.pane
  sheet_margin --> margins : size.px
```

```mermaid
stateDiagram-v2
  [*] --> ThemeFill
  ThemeFill : bg theme background, theme ink
  ProgramInk : no fill, programInk colours
  ThemeFill --> ProgramInk : program_background is #rrggbb
  ProgramInk --> ThemeFill : program_background is null
```

### Signatures

**`herdr-app/.config/herdr-app/layouts/right.json`** — one window, sheet on the left, sidebar on the right. Rewritten in `main.json`'s key order, so a text diff against main shows only the mirror edits.

- Root, in order: `id: root`, `cloned_from: {name: "main", version: "0.1.19"}`, `type: row`, `options` (`pane_gaps`, then `sheet_margin`), `titlebar: none`, `traffic_lights: [12, 16]`, `background: chrome`, `terminal_padding: [6, 18]`, `theme` (the blue pair), `children: [work, sidebar]`. No `divider`, no `preview`.
- `work`: `column`, `resizable: false`, children `tabs`, `work-body`, `work-bottom`, `status`, `golden-ratio`.
- `tabs`: block, `size.px` 42, `window_drag: true`, mod `tabs-right`.
- `work-body`: `row`, `resizable: false`, no `padding`, no `gap`; children `sheet-left-margin`, `sheet`, `sheet-right-margin`.
- `sheet-left-margin`: `row`, `size.px` 8, `children: []`, not hidden (nothing in `tabs-right` toggles it).
- `sheet`: `row`, `background: background`, `corners: {radii: [11, 11, 11, 11], outside: "chrome"}`, `divider: {width: 1, color: "border"}`, `children: [main]`.
- `main`: block, `background: border`, `content: {tab: "active", pane: {gap: 1, background: "background", border: {width: 1, color: "background"}, focus: {width: 1, color: "accent"}, focus_lone: false, veil: 0.15, lone: true, header: {content: {mod: "pane-right"}, program_background: true, height: 32}}}`. No `radius`, `reveal` or `position`.
- `sheet-right-margin`, `work-bottom`: `row`, `size.px` 8, `children: []`.
- `status` (workspace-status, 28 px) and `golden-ratio` (0 px, same props): unchanged, after `work-bottom`.
- `sidebar`: unchanged (`brand`, `sidebar-lists` with `space-folders` and `agents`, `sidebar-footer`).
- Option `pane_gaps`: main 0.1.19's declaration verbatim (off/4/8/12, default off), with the `panel` key removed from the `"4"`, `"8"` and `"12"` patches. Unknown ids would be a layout error.
- Option `sheet_margin`: `kind: choice`, label "Sheet margin", description "Space around the sheet on the left, right and bottom.", values `0`/`4`/`8`/`12`, default `"8"`. `set` holds `"0"`, `"4"` and `"12"`: `"0"` sets `hidden: true` on the three margin rows; `"4"` and `"12"` set `size: {px: n}` on them. `"8"` has no entry, as `pane_gaps` treats `"off"`: the file itself is the default.

Mirror edits (right.json vs shipped main.json 0.1.19), applied by the look test:

1. Root `children` order is `[work, sidebar]`.
2. Root: `preview` dropped; `theme` and `cloned_from` added.
3. Options: `sidebar_button`, `space_marks` and `helpers` dropped; `sheet_margin` added; `pane_gaps` without `panel` entries.
4. `tabs`: mod `tabs-right`, 42 px.
5. `sheet-left-margin` has no `hidden`.
6. `sheet` has no `panel` child.
7. `main` header mod is `pane-right`.
8. `work` gets `status` and `golden-ratio` after `work-bottom`.
9. `sidebar` is the personal sidebar.

**`herdr-app/.config/herdr-app/mods/pane-right/`** (new) — the pane header with program ink and no line beneath it. Written by hand as `mod.clone` would write it (never `herdr-app do mod.clone`, which writes into `~/.config`): shipped `~/.config/herdr-app/mods/pane/` with `mods/pane/` rewritten to `mods/pane-right/`; `close.svg`, `split-down.svg`, `split-right.svg`, `unzoom.svg`, `zoom.svg` byte-equal; `mod.json` = shipped `{"place": "none", "title": "Pane header"}` plus `cloned_from: {name: "pane", version: "0.1.20"}`. Hand edits to `main.js`:

- P1: insert `export function programInk(theme, background) {…}` after `folder()`: the body verbatim from shipped `sheet-pane/main.js`, plus `export` so node tests can import it (as `golden-ratio` exports its planner).
- P2: `render` reads the pane first: `const p = this.me(); if (!p) return div(); const background = p.program_background; const t = background ? programInk(theme(), background) : theme();`.
- P3: `.bg(t.background)` → `.when(!background, el => el.bg(t.background))`.
- P4: delete `.when(!bottom, el => el.border_b(1))`. The bottom-position `border_t` and `paneFrame` stay, so the edit list stays short.

Public interface: the default export `class Pane extends View` (reads `props().pane`) is unchanged; new named export `programInk(theme: Theme, background: String) -> Theme`.

**`herdr-app/.config/herdr-app/mods/tabs-right/main.js`** — a third hand edit: drop `.border_b(1).border_color(t.border)` from the bar's root `h_flex` (line 101 today).

**`test/herdr_app_look_test.rb`** — new or replaced tests, each with `#: () -> void`:

- `test_the_sheet_holds_the_ported_look`: literal `sheet` and `main` fields; replaces `test_panes_are_cards_on_the_frame`; runs everywhere.
- `test_the_root_paints_chrome_with_sheet_padding`: `background: chrome`, `terminal_padding [6, 18]`, no root `divider`.
- `test_the_sheet_stands_out_from_the_chrome`: in both owned themes `background` ≠ `chrome`, and `border` ∉ {`background`, `chrome`}.
- `test_the_work_column_order`: `tabs work-body work-bottom status golden-ratio`.
- `test_the_sheet_holds_only_the_main_block`: `work-body` holds the three ids, `sheet` holds `[main]`, no `panel`; replaces `test_the_work_body_holds_only_the_main_block`.
- `test_the_layout_mirrors_the_shipped_main_layout`: applies the mirror edits and compares with `~/.config/herdr-app/layouts/main.json`; skips when it is missing.
- `test_sheet_margin_sets_the_three_margins`, `test_the_authored_margins_match_the_default`, `test_pane_gaps_rounds_each_pane_instead_of_the_sheet`, `test_every_option_patch_names_one_existing_node`, `test_the_options_patch_disjoint_nodes`.
- `test_the_pane_headers_show_the_cloned_pane_mod`: `pane-right`, 32 px, `program_background: true`; no `pane` mod left.
- `test_the_cloned_pane_mod_differs_from_pane_only_in_the_hand_edits`: shipped `pane` + path rewrite + P1–P4 (P1 text taken from shipped `sheet-pane`), `mod.json`, byte-equal SVGs; skips when the shipped mod is missing.
- `test_herdr_app_accepts_the_cloned_pane_mod`.
- `test_the_cloned_pane_mod_drops_its_fill_and_line_under_a_program`: reads the package's `pane-right/main.js` only (runs everywhere): the fill sits behind `when(!background`, and `border_b(` is absent.
- `cloned_main` (tabs) also removes the tab-bar line; a new constant holds that text, and `test_the_cloned_tabs_mod_differs_from_tabs_only_in_the_padding` is renamed `..._only_in_the_hand_edits`.
- `cards_on_a_frame` and `pane_frame` go; the shared clone helpers take the source mod folder so tabs and pane clones share them. The class comment says "the sheet".

**`test/herdr_app_pane_right_test.rb`** (new) — node tests of the exported `programInk` through `HerdrAppModCopy`, each with `#: () -> void`:

- `test_program_ink_writes_white_on_a_dark_program_background` (`#002b36` → foreground `#ffffff`).
- `test_program_ink_writes_black_on_a_light_program_background` (`#fdf6e3` → foreground `#000000`).
- `test_program_ink_keeps_the_theme_colors_it_does_not_replace` (for example `border`).

**`test/herdr_app_mod_copy.rb`** — `HOST_EXPORTS` gains `theme` and `home` for `herdr`, `svg` and `image` for `gpui-kit`, and a `gpui-base` module with `h_flex`, so `pane-right` imports in node.

**`test/herdr_app_package_test.rb`** — the exact tracked list gains `mods/pane-right/{close.svg,main.js,mod.json,split-down.svg,split-right.svg,unzoom.svg,zoom.svg}`; `test_the_generated_mod_files_are_ignored` gains `pane-right`.

Not checked: the dotfiles repository declined Steep and rbs_rails.

### Complexity

No queries. Three childless rows, constant in pane count. `programInk` runs once per header render while a program background is set: O(1) per pane, as in `sheet-pane`. Test comparisons are O(layout nodes).

### Invariants

- Every id in an option `set` names one node in `right.json` (the layout reader rejects unknown ids).
- `pane_gaps` and `sheet_margin` patch disjoint nodes, so file order never decides a field.
- The authored margin rows equal the `sheet_margin` default (8 px).
- Every `pane_gaps` value that rounds panes also clears `sheet.corners`.
- The sheet holds only `main`; no `panel`.
- `right.json` equals shipped `main.json` after the mirror edits.
- `pane-right` equals shipped `pane` after the path rewrite and P1–P4; `tabs-right` equals shipped `tabs` after its three hand edits.

### Alternatives

- **Mirror main fully** (chosen): main's key order, node ids and option shapes; re-syncs become a diff. Cost: nearly every line of `right.json` changes, and the comparison tests skip without a shipped herdr-app.
- **Main's nodes in right's order** (rejected): smaller diff, but no `cloned_from` bump and no comparison against main, so drift goes unseen.
- **Smallest diff via padding** (rejected): `work-body` padding replaces two margin rows, but padding cannot give a bottom margin without a top one, and the structure drifts from main.

## Design decisions

- Sheet margin 0 hides the three margin rows (`hidden: true`) instead of sizing them to 0 px. AGENTS.md documents visibility patches; a 0 px `row` set through an option is unproven, and no tool checks a layout before merge. Etienne agreed the design without choosing; this is the safer default.
- `pane-right` keeps `paneFrame` and the bottom-position `border_t` from the shipped mod, so the clone test lists only four hand edits. The header is always at the top in `right.json`, so that code never draws.
- `cloned_from` for `pane-right` records herdr-app 0.1.20, the installed version, as `mod.clone` would.

## Integration points

- herdr-app 0.1.20 layout reader and Settings > Look (options, `set` patches).
- Shipped, read-only references under `~/.config/herdr-app/`: `layouts/main.json`, `mods/pane/`, `mods/sheet-pane/main.js`, `mods/tabs/`, read by the look test.
- `settings.json` (`layouts.right`): herdr-app writes option values there when Etienne changes them.
- GNU Stow: the new `mods/pane-right/` folder needs `stow -t "$HOME" herdr-app`, run by Etienne from the main checkout after merge.

## Files that change

- `herdr-app/.config/herdr-app/layouts/right.json` — the sheet, margins, options, header mod, root background and padding, in main's key order.
- `herdr-app/.config/herdr-app/mods/pane-right/main.js`, `mod.json`, `close.svg`, `split-down.svg`, `split-right.svg`, `unzoom.svg`, `zoom.svg` — new clone of the shipped `pane` mod with P1–P4.
- `herdr-app/.config/herdr-app/mods/tabs-right/main.js` — drop the tab-bar bottom line.
- `test/herdr_app_look_test.rb` — tests for the sheet, options, mirror edits and both clones.
- `test/herdr_app_package_test.rb` — tracked file list and generated-file list gain `pane-right`.
- `test/herdr_app_pane_right_test.rb` (new) — node tests of `programInk`.
- `test/herdr_app_mod_copy.rb` — module stubs for the names `pane-right` imports.

## Order of work

1. Write `test_the_sheet_holds_the_ported_look`; run it; watch it fail on today's card layout.
2. Rewrite `right.json` in main's order with the sheet, margins and header settings; run the layout tests to green.
3. Add `test_the_layout_mirrors_the_shipped_main_layout` and the option tests (`sheet_margin`, `pane_gaps`, ids, disjoint nodes, default margins); watch them fail; add both options to `right.json`; run to green.
4. Add the `pane-right` clone, source and node tests and the package-list entries; extend `HerdrAppModCopy`; watch them fail; write `mods/pane-right/` (copy, path rewrite, P1–P4, `mod.json`); run to green, including `herdr-app check`.
5. Extend the tabs clone test with the tab-line edit; watch it fail; drop the line in `tabs-right/main.js`; run to green.
6. Run `bin/test`, then the lefthook linters (rubocop on the test files, markdownlint on `plan.md`).
7. Record evidence: test output and `herdr-app check` for both mods. The live check stays a stated limitation for after merge.

## Risks

- A layout error appears only in the live window after merge and stow; nothing here loads `right.json` beforehand. Mitigation: the id and option tests, the mirror comparison against a layout that loads, and `hidden` for margin 0.
- Mirror and clone tests read shipped files under `~/.config/herdr-app` and skip on a machine without herdr-app; only the literal tests guard there.
- A herdr-app update that changes `main.json`, `pane`, `sheet-pane` or `tabs` makes the comparison tests fail until the clones are re-synced. That is intended: drift shows.
- Old saved clicks in `layouts/.state/` (header height 30, card look) lose to the edited file, as herdr-app documents.
- Choosing a non-default option writes `layouts.right` into the tracked `settings.json`; that file then shows as changed, as with any layout option.
- The window shows the old look until Etienne runs `stow` after merge; a `stow` from the worktree would dangle after merge.

## Proof

- The active tab reads as one rounded sheet on chrome with 8px margins and the status row beneath → `test/herdr_app_look_test.rb` `test_the_sheet_holds_the_ported_look`, `test_the_work_column_order`, `test_the_authored_margins_match_the_default`; check after merge: switch to `right`, `herdr-app status` shows no `layout.error`, `herdr-app shot` shows the sheet.
- Split panes have a 1px divider, an accent focus line and a veil → `test/herdr_app_look_test.rb` `test_the_sheet_holds_the_ported_look`.
- A lone pane shows no accent line → `test/herdr_app_look_test.rb` `test_the_sheet_holds_the_ported_look` (`focus_lone: false`).
- nvim turns the header into its background with readable text and no line → `test/herdr_app_look_test.rb` `test_the_cloned_pane_mod_differs_from_pane_only_in_the_hand_edits`, `test_the_pane_headers_show_the_cloned_pane_mod`, `test_herdr_app_accepts_the_cloned_pane_mod`; check after merge: open nvim in a split pane and look at its header.
- A plain shell header shows theme background, name and folder, no line → `test/herdr_app_look_test.rb` `test_the_cloned_pane_mod_differs_from_pane_only_in_the_hand_edits`, `test_the_cloned_pane_mod_drops_its_fill_and_line_under_a_program`.
- Header text stays readable on dark and light program backgrounds → `test/herdr_app_pane_right_test.rb` `test_program_ink_writes_white_on_a_dark_program_background`, `test_program_ink_writes_black_on_a_light_program_background`, `test_program_ink_keeps_the_theme_colors_it_does_not_replace`.
- Settings > Look lists Sheet margin and Pane gaps; 0 hides the margins, 12 widens them → `test/herdr_app_look_test.rb` `test_sheet_margin_sets_the_three_margins`, `test_every_option_patch_names_one_existing_node`; check after merge: pick 0 and 12 in Settings > Look.
- Pane gaps 8 turns panes into rounded cards; Off restores the sheet → `test/herdr_app_look_test.rb` `test_pane_gaps_rounds_each_pane_instead_of_the_sheet`, `test_the_layout_mirrors_the_shipped_main_layout`.
- `cmd-b` leaves the right margin in place → `test/herdr_app_look_test.rb` `test_the_sheet_holds_only_the_main_block` (`sheet-right-margin` is a plain row no mod toggles).
- Golden ratio and tab-bar window controls still work, with no line under the tab bar → `test/herdr_app_look_test.rb` `test_the_golden_ratio_block_lives_in_the_work_column_not_the_sidebar`, `test_the_cloned_tabs_mod_differs_from_tabs_only_in_the_hand_edits`, `test_herdr_app_accepts_the_cloned_tabs_mod`.
- No root divider, chrome background, padding [6, 18] → `test/herdr_app_look_test.rb` `test_the_root_paints_chrome_with_sheet_padding`.
- Invariant: option ids exist and patch disjoint nodes, enforced by the herdr-app layout reader → `test/herdr_app_look_test.rb` `test_every_option_patch_names_one_existing_node`, `test_the_options_patch_disjoint_nodes`.
- Invariant: the sheet holds only `main`, enforced by `right.json` → `test/herdr_app_look_test.rb` `test_the_sheet_holds_only_the_main_block`.
- Invariant: the sheet stands out from chrome in both owned themes, enforced by the theme files → `test/herdr_app_look_test.rb` `test_the_sheet_stands_out_from_the_chrome`.

Per changed file, the tests expected:

- `layouts/right.json`: `the sheet holds the ported look`, `the root paints chrome with sheet padding`, `the work column order`, `the sheet holds only the main block`, `the layout mirrors the shipped main layout`, `sheet margin sets the three margins`, `the authored margins match the default`, `pane gaps rounds each pane instead of the sheet`, `every option patch names one existing node`, `the options patch disjoint nodes`, `the pane headers show the cloned pane mod`.
- `mods/pane-right/`: `the cloned pane mod differs from pane only in the hand edits`, `the cloned pane mod drops its fill and line under a program`, `herdr-app accepts the cloned pane mod`, `programInk writes white on a dark program background`, `writes black on a light one`, `keeps the theme colors it does not replace`; package `the package holds only etiennes files`, `the generated mod files are ignored`.
- `mods/tabs-right/main.js`: `the cloned tabs mod differs from tabs only in the hand edits`, `herdr-app accepts the cloned tabs mod`.

Test setup: plain JSON and source reads of the package and of shipped files under `~/.config/herdr-app`; tests that need a shipped file skip without it; `programInk` runs in node on a mod copy with host-module stubs, as the golden-ratio tests do; `herdr-app check` runs in a scratch `HERDR_APP_HOME` as the tabs test does today.

---
Domain skills applied: software-design, glossary, diagrams, dotfiles-maintenance.

## Critique

### Round 1 (Codex gpt-6.1-sol)

- The work order cannot reach its green checkpoint: the mirror test from step 1 needs the options that step 3 adds → fixed (step 1 writes only the literal look test; the mirror test moves to step 3 with the options)
- The new header behaviour has no portable regression coverage: the clone test and `herdr-app check` skip without herdr-app → fixed (`programInk` is exported and tested in node through `HerdrAppModCopy` for dark and light backgrounds; a package-only source test checks the skipped fill and the missing line)
  - A full `Pane.render` test with mocked gpui-kit builders was not taken: the stubs would need every fluent style method, which costs more than it proves over the source test.
