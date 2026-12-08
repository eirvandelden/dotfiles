# Plan: Trim the right layout

Author: Etienne van Delden. Status: accepted (2026-12-08). Type: chore. Delivery: step-by-step.

## Problem

After PR #319 the `right` layout of herdr-app looks different from herdr's default layout in four ways Etienne does not want.

- The tabs are separate pills. In the default layout the active tab connects to the sheet.
- A status bar at the bottom takes space and he never reads it.
- The sidebar footer holds a settings button he does not use.
- The sidebar top row holds the herdr icon, the search icon and the hide-sidebar icon. He uses none of them.

## Proposed outcome

The `right` layout shows connected tabs like the default layout, no status bar, and a sidebar that holds only the spaces and agents lists.

## Affected users and systems

Etienne's herdr-app, through `herdr-app/.config/herdr-app/layouts/right.json` and the `tabs-right` mod. The window buttons live in the tabs bar on the right and stay.

## Constraints

- `tabs-right` stays a clone of a shipped mod, with hand edits named in the tests.
- `settings.json` stays as it is (`pane_gaps: 4`, `sheet_margin: 0`).
- No dependency, no stow run.

## In scope

- Remove the `status`, `brand` and `sidebar-footer` blocks from `right.json`.
- Re-clone `mods/tabs-right` from the shipped `sheet-tabs` mod, with the hand edits listed under Design.
- Tabs bar height 42 → 46.
- Update and add tests.

## Out of scope

- `settings.json` (pane gaps, sheet margin).
- The `main` layout and any shipped mod.
- A way to reach the add-machine button again (the footer held it).
- The `workspace-status` and `workspace-chrome` mods stay installed.

## Acceptance criteria

- The active tab is filled with the sheet color and has the foot corners of `sheet-tabs`.
- The layout has no `status` node: the work column holds `tabs`, `work-body`, `work-bottom` and `golden-ratio`.
- The sidebar holds only the spaces and agents lists: no `brand` and no `sidebar-footer` node.
- The window buttons and the new-tab button still show in the tabs bar.
- `herdr-app check` accepts the cloned mod.

## Flagged concerns

With `pane_gaps` 4 the sheet paints `chrome` and each pane is its own rounded card, so the active tab may sit over a gap instead of joining a pane. The settings stay; if the live check shows an unconnected look, `pane_gaps: off` is a follow-up for Etienne to choose.

## Decisions

- Remove the whole sidebar footer, add-machine button included — Etienne wants no settings button and named no other footer use.
- Remove the whole sidebar top row — the window buttons are in the tabs bar on the right, not in the sidebar.
- Connected tabs come from the shipped `sheet-tabs` look — Etienne named the herdr default theme as the reference.
- Step-by-step delivery — no autonomous delivery was requested.

## Open questions

None.

## Design

### Domain terms

Sheet, tabs bar, sidebar (see `GLOSSARY.md`). No new term.

### Diagrams

Not affected: layout JSON and one JS view, no object model change.

### Signatures

Not affected: no Ruby code changes besides tests.

Not checked: the dotfiles repository declined Steep and rbs_rails.

### Complexity

Not affected: three fewer blocks render.

### Invariants

- The clone differs from `sheet-tabs` only in the hand edits, and assets equal the shipped ones. Enforced by `test_the_cloned_tabs_mod_differs_from_sheet_tabs_only_in_the_hand_edits`.

### Alternatives

- Use the shipped `sheet-tabs` as is: rejected, it assumes a left sidebar (width padding, left margin toggle, restore button).
- Edit the pill look in `tabs-right` by hand: rejected, it drifts from the shipped look and from future re-clones.

## Design decisions

`tabs-right` hand edits against `sheet-tabs`: drop the sidebar-width term from the left padding; drop the sidebar code (`syncSidebar`, `rememberWidth`, left-margin toggle, restore-sidebar button, `sidebar.js` import); drop the Files and Changes panel code as the current clone does; rename asset paths `mods/sheet-tabs/` → `mods/tabs-right/`. The implementer finds the exact code in the shipped file.

## Integration points

`herdr-app` reads the layout and mod through the stow links. Shipped mods sit in `~/.config/herdr-app/mods/`.

## Files that change

- `herdr-app/.config/herdr-app/layouts/right.json` — remove three blocks, tabs height 46.
- `herdr-app/.config/herdr-app/mods/tabs-right/` — `main.js`, `mod.json`, `foot-left.svg`, `foot-right.svg`; the window-button svgs stay if the clone uses them.
- `test/herdr_app_look_test.rb`, `test/herdr_app_package_test.rb`, `test/herdr_app_mod_copy.rb` — updated and new tests.

## Order of work

1. Write the layout tests (no `status`, `brand`, `sidebar-footer`; work column order; sidebar holds the two lists). Run them, watch them fail.
2. Edit `right.json` until they pass.
3. Write the clone tests against `sheet-tabs` (source name, hand edits, assets). Watch them fail.
4. Re-clone `tabs-right` from `sheet-tabs` with the hand edits until they pass.
5. Run `bin/test` and the linters.
6. Live check in the running core.

## Risks

- A shipped `sheet-tabs` change after the clone breaks the equality test, as intended: re-clone.
- The window buttons or traffic-light padding break in the clone: caught by the live check.

## Proof

- The active tab is filled with the sheet color and has the foot corners → `test/herdr_app_look_test.rb` `test_the_cloned_tabs_mod_draws_connected_tabs`
- The layout has no `status` node → `test/herdr_app_look_test.rb` `test_the_work_column_order`
- The sidebar holds only the spaces and agents lists → `test/herdr_app_look_test.rb` `test_the_sidebar_holds_only_the_lists`
- The window buttons and the new-tab button still show → check: live check in the running core, see Order of work step 6
- `herdr-app check` accepts the cloned mod → `test/herdr_app_look_test.rb` `test_herdr_app_accepts_the_cloned_tabs_mod`
- Invariant: the clone differs from `sheet-tabs` only in the hand edits, enforced by the clone test → `test/herdr_app_look_test.rb` `test_the_cloned_tabs_mod_differs_from_sheet_tabs_only_in_the_hand_edits`

Per changed file, the unit tests expected:
- `test/herdr_app_look_test.rb`: the tests named above; the old pill and `tabs` clone tests change to `sheet-tabs`.

Test setup: the tests read the layout and mod files from the repository and the shipped mods from `~/.config/herdr-app/mods/`; they skip when herdr-app is not installed.

---
Domain skills applied: None.
