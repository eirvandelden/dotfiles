# Plan: Issues panel in herdr-app

Author: Etienne van Delden de la Haije. Status: accepted (2026-12-02). Type: chore. Delivery: autonomous. Codex review: no.

## Problem

In herdr-app Etienne cannot see or act on the GitHub issues of the repository he works in. He leaves the window for github.com or a `gh` terminal to read an issue an agent mentions, to comment, or to close one.

## Proposed outcome

The right side panel holds an Issues view beside Files and Changes. It follows the repository of the focused terminal, lists open and closed issues, lists issue numbers seen on the focused terminal, and opens an issue in a GitHub-style view with comments, labels and close or reopen. Etienne opens it with an Issues button in the tab bar, next to Files and Changes, or with the leader key `; i`.

## Affected users and systems

- Etienne, in herdr-app on every machine that runs this dotfiles repository.
- `packages.conf` (`HERDR_APP_MODS`) and install task 55, which clone and link third-party mods.
- The stowed herdr-app package: `layouts/right.json`, `keys.json`, `mods/tabs-right/main.js`.
- `gh`, which the issues mod runs, logged in on each machine.

## Constraints

- Upstream: https://github.com/jankeesvw/herdr-issues, MIT. The mod is `mods/issues` there. Claims about it were read at commit `15ffaad0` (2026-11-03): `main.js` imports `./viewer.js` and `./icons.js`; `icons.js` writes icons to `${appHome()}/data/issues/icons/` and names them `data/issues/icons/<name>.svg`.
- The mod needs `gh` logged in. It caches in `~/.config/herdr-app/data/issues/`. That folder is outside the repository: never stow or commit it.
- A stowed mod cannot use a path import (glossary: Path import, Stowed mod). The upstream `main.js` imports `./viewer.js` and `./icons.js`, so it cannot be a stowed mod.
- Etienne runs stow (`stow -t "$HOME" herdr-app`), task 55 against his real home and the herdr-app restart himself. Agents never run stow. Agents may run task 55 only with a scratch `HOME` and a scratch `HERDR_APP_MODS_DIR`.
- A herdr-app sandbox runs under `env -i` with a scratch, short `HERDR_APP_HOME` and its own short `HC_SESSION`, so it never touches the default core. It is stopped by pid, never with `app.quit`.
- No work references in this public repository.
- Permissions: the new third-party mod in `HERDR_APP_MODS` is approved by this request (playbook rule 11). No gems, system tools, migrations or deploy files.
- `tabs-right` is a clone of the shipped `tabs` mod. `test/herdr_app_look_test.rb` pins it to the shipped file plus named hand edits; each new hand edit joins that list.

## In scope

- Add `issues=jankeesvw/herdr-issues:mods/issues` to `HERDR_APP_MODS` in `packages.conf`.
- Add an `issues` block (`{"id": "issues", "type": "block", "content": {"mod": "issues"}}`) to the `panel-body` stack in `layouts/right.json`, after `changes`.
- Add an Issues panel button to `mods/tabs-right/main.js`, after Changes, shown when the layout holds an `issues` block.
- Let the per-space panel restore in `tabs-right` keep `issues` as a choice when the layout holds the block.
- Bind `; i` in `keys.json` to `layout.select` with `{"stack": "panel-body", "child": "issues"}`.
- Update the tests that pin these files.

## Out of scope

- Upstream's tab-bar button block (`issues` with `props.button`) and upstream's `layouts/main-issues.json`.
- Vendoring the mod's files into this repository.
- Any change to the upstream mod itself.
- Running stow, task 55 or a herdr-app restart.
- The shipped `tabs` mod and `workspace.panels` settings.

## Acceptance criteria

- After task 55, `~/.config/herdr-app/mods/issues` links to the clone of `jankeesvw/herdr-issues` at `mods/issues`, and `herdr-app check` accepts it.
- With the right layout, the tab bar shows Files, Changes and Issues buttons. Clicking Issues opens the side panel on the Issues view; clicking it again closes the panel.
- A space's stored panel choice may hold `issues`: the restore accepts it as it accepts Files and Changes. The restore itself lags one space switch for every panel, in the shipped tabs mod too; that pre-existing bug is fixed on a separate branch.
- Pressing `; i` selects the Issues view in the side panel.
- In a layout without an `issues` block, the tab bar shows only Files and Changes, as today.

## Decisions

- Install the mod through `HERDR_APP_MODS` and task 55, like `space-folders` — vendoring into the stow package fails: upstream's path imports leave the mod folder under file-by-file links. This replaces the brainstorm's "vendor the mod" decision.
- Add an `issues` block to the `panel-body` stack in `layouts/right.json`, beside files and changes — from the brainstorm.
- Skip upstream's tab-bar button — tabs live in the right sidebar via the tabs-right mod (brainstorm).
- Open the panel both ways: an Issues button in tabs-right and the leader key `; i` — mouse and keyboard access. `keys.json` binds one command per key and no command both selects and shows, so `; i` selects Issues and, with the panel hidden, `; f` then shows it.
- Type: chore — Etienne's choice; remaining details take defaults stated in their sections.
- Delivery: autonomous, Codex review: no — small change; the Claude reviewer agent suffices.
- Upstream's `layouts/main-issues.json` is not used — `right.json` is the only layout; task 55 links only `mods/issues`.
- Design: the minimal two-hand-edit design with the runtime icon path `data/issues/icons/issue.svg` — fewest edits to the cloned tabs mod, no new tracked file; a blank icon before the mod's first run is acceptable.
- Accept the maintenance cost of the hand edits: after a herdr-app update that changes the shipped tabs `main.js`, a person re-applies three edits — no reason given.
- Deliver with the per-space restore bug as a known pre-existing limitation; fix it on a separate branch — the sandbox showed the restore lags one switch for Files and Changes in the shipped tabs mod as well (decided 2026-12-02).
- Glossary: add Cloned tabs mod, Panel button and Third-party mod — Etienne agreed these three terms; "Hand edit" is not added.

## Open questions

None.

## Design

### Domain terms

- Existing: Stowed mod, Path import, Leader, Host module.
- New, agreed for `GLOSSARY.md`:
  - **Cloned tabs mod** — `mods/tabs-right`: `herdr-app do mod.clone tabs` output plus the hand edits that `test/herdr_app_look_test.rb` names. Avoid: fork.
  - **Panel button** — a tab-bar button that selects one child of the `panel-body` stack and shows or hides the `panel` column.
  - **Third-party mod** — a mod that `packages.conf` lists in `HERDR_APP_MODS`; task 55 clones it and links its folder into `~/.config/herdr-app/mods/`. Avoid: vendored mod.

### Diagrams

```mermaid
classDiagram
  class Tabs {
    +init()
    +wheel(e)
    +syncPanel(space, panel, body, enabled)
    +render()
  }
  class PanelBodyStack {
    id = "panel-body"
    active
  }
  class FilesBlock
  class ChangesBlock
  class IssuesBlock {
    mod = "issues"
  }
  class IssuesMod {
    third-party, HERDR_APP_MODS
    writes data/issues/icons/issue.svg
  }
  Tabs --> PanelBodyStack : layout.select / layout.show panel
  PanelBodyStack *-- FilesBlock
  PanelBodyStack *-- ChangesBlock
  PanelBodyStack *-- IssuesBlock : new
  IssuesBlock --> IssuesMod : runs
  Tabs ..> IssuesMod : icon path only
```

### Signatures

`Tabs` (`herdr-app/.config/herdr-app/mods/tabs-right/main.js`) draws the tab bar and its panel buttons and keeps each space's panel choice. Its public messages do not change. JavaScript, so no RBS. Two new hand edits in `render()`, applied after the existing `mods/tabs/` rename and padding edit:

```js
// hand edit: enabled (shipped line ~132)
const enabled = shared("workspace.panels") ?? ["files", "changes"];
// becomes
const enabled = (shared("workspace.panels") ?? ["files", "changes"]).filter(id => id !== "issues").concat(find(root, "issues") ? ["issues"] : []);

// hand edit: Issues panel button, one new line after the Changes button line
      .when(enabled.includes("issues"), el => el.child(panelButton("issues", "Issues", "data/issues/icons/issue.svg")))
```

`syncPanel` is unchanged: a stored `issues` passes its `enabled.includes(stored)` check because `enabled` now holds `issues`.

`HerdrAppLookTest#cloned_main(shipped)` changes from one `sub` to a `HAND_EDITS` table (`shipped text => cloned text`, applied in order with block-form `sub`): the padding edit, the `enabled` edit, the Changes line followed by the Issues line.

Not checked: this repository's Ruby tests carry inline RBS only where they already do; no Steep run applies to JavaScript or JSON.

### Complexity

One extra `find(root, "issues")` tree walk per tab-bar render, over about 20 layout nodes; `render()` already walks the tree three times. No network calls in tabs-right. The issues mod's own `gh` calls are upstream's (every 30 seconds while the panel is open). No database.

### Invariants

- The cloned tabs mod equals the shipped tabs `main.js` plus exactly the `HAND_EDITS`, in order; each edit's shipped anchor exists in the shipped file. Enforced by `test/herdr_app_look_test.rb` (skips where herdr-app's shipped tabs mod is missing, as in CI).
- The Issues panel button shows only when the active layout holds an `issues` node. Enforced by the `find(root, "issues")` term in `enabled` and the `.when(enabled.includes("issues"), …)` gate.
- No stowed mod holds a path import. Enforced by the existing `test_no_mod_holds_a_path_import`; the edits add no import and the issues mod is not stowed.
- The `panel-body` stack holds `files`, `changes`, `issues`, in that order. Enforced by a new look test.

### Alternatives

- Vendor the five upstream files into the stow package — rejected: upstream's `./viewer.js` and `./icons.js` imports are path imports, which herdr-app refuses from a stowed mod.
- Vendor with the imports inlined into one `main.js` — rejected: a hand-merged ~60 KB fork that drifts from upstream.
- Layout-driven panel buttons (buttons from the `panel-body` children, `PICKABLE`/`LOOKS` tables) — rejected: five hand edits instead of two, a duplicated list of pickable panels, and no panel beyond Issues is planned.
- Own tracked `mods/tabs-right/issue.svg` — rejected by Etienne in favour of no new file.

## Design decisions

- Defaults (chore, not asked): the `issues` block goes after `changes`. The tests that pin the touched files are updated; the new tests are static file checks, matching the existing herdr-app tests.

## Integration points

- `install/tasks/55_install_herdr_app_mods.sh` and `install_herdr_app_mods` in `install/utils.sh`: clone `jankeesvw/herdr-issues` to `~/.local/share/herdr-app-mods/` and link `mods/issues`, then run `herdr-app check` on the link. Unchanged code; only its input list grows.
- herdr-app's `layout.select`, `layout.show`, `layout.hide` commands and `shared("workspace.panels")`.
- `gh` on Etienne's machine, logged in (upstream requirement).

## Files that change

- `packages.conf` — add `issues=jankeesvw/herdr-issues:mods/issues` to `HERDR_APP_MODS`.
- `herdr-app/.config/herdr-app/layouts/right.json` — add the `issues` block to `panel-body` after `changes`.
- `herdr-app/.config/herdr-app/mods/tabs-right/main.js` — the two hand edits above.
- `herdr-app/.config/herdr-app/keys.json` — `"; i": {"command": "layout.select", "args": {"stack": "panel-body", "child": "issues"}}` in `global`, after `"; f"`.
- `test/herdr_app_look_test.rb` — `HAND_EDITS` table and renamed pin test; Issues button test; panel-body children test.
- `test/herdr_app_keys_test.rb` — `"; i"` in `LEADER_MAP`.
- `test/herdr_app_mods_install_test.rb` — `HERDR_APP_MODS` lists the issues entry; the fixture builds a bare upstream for each `HERDR_APP_MODS` entry (space-folders and issues), and the success test expects one `check` call and one link per mod.
- `agents/.agents/skills/dotfiles-maintenance/references/herdr-app-look.md` — the re-clone procedure names the three hand edits and the renamed pin test, so a re-clone keeps the Issues edits.
- `GLOSSARY.md` — the three agreed terms, in the glossary commit after acceptance.

## Order of work

1. Update `test/herdr_app_mods_install_test.rb`: the issues entry assertion and a fixture upstream per `HERDR_APP_MODS` entry; run it; watch the entry assertion fail. Add the entry to `packages.conf`; run the whole file green.
2. Add the panel-body children test to `test/herdr_app_look_test.rb`; watch it fail. Add the `issues` block to `right.json`; run it green.
3. Add `"; i"` to `LEADER_MAP`; watch the keys test fail. Add the binding to `keys.json`; run it green.
4. Turn `cloned_main` into the `HAND_EDITS` table with the two new edits and add the Issues button test; watch both fail. Make the two hand edits in `tabs-right/main.js`; run them green.
5. Run `bin/test`, then `lefthook run pre-commit` (rubocop, yamllint, shellcheck, no-hardwrap) on the touched files.
6. Update `herdr-app-look.md` for the three hand edits.
7. Run the checks under Proof and record them with `delivery-evidence`. Record as a limitation what no script can do: a mouse click on a panel button.

## Risks

- herdr-app's behaviour for a layout block whose mod is not installed yet (fresh machine before task 55) is unverified. Mitigation: task 55 runs in `install.sh` right after stow; the check below records what the app shows.
- `svg()` with a missing icon file before the issues mod's first run: expected a blank 14 px space. The check below records it.
- A herdr-app update that changes the shipped tabs `main.js` around the anchors fails the look pin test with "re-clone it"; a person then re-applies the hand edits.
- Upstream changes arrive by fast-forward on each task 55 run; a breaking upstream change fails `herdr-app check` and the task prints the rollback.

## Proof

- After task 55 the issues mod is linked and accepted → check: run `HERDR_APP_MODS_DIR=<scratch> HOME=<scratch home> install/tasks/55_install_herdr_app_mods.sh` against the real GitHub remote, then `herdr-app check <scratch home>/.config/herdr-app/mods/issues` exits 0.
- `packages.conf` lists the issues mod → `test/herdr_app_mods_install_test.rb` `test_packages_conf_lists_issues`
- The tab bar shows Files, Changes and Issues buttons; Issues opens and closes the panel → `test/herdr_app_look_test.rb` `test_the_cloned_tabs_mod_offers_the_issues_panel_button` (static), plus check: in a herdr-app sandbox (see Constraints) with the right layout, stowed-style links and the linked issues mod, `herdr-app shot` shows three panel buttons. herdr-app has no click command, so the check runs the commands the button runs (`layout.select` panel-body/issues, `layout.show panel`, then `layout.hide panel`); `herdr-app status` and a shot show the Issues view open, then the panel closed, with the Issues button selected while open. The click itself stays a recorded limitation.
- A space's open Issues panel comes back after a space switch → check: in the same sandbox with two spaces, open Issues in space A and Files in space B; switch to B, then back to A; `herdr-app status` shows `issues` active and the panel shown in A, and `files` in B.
- `; i` selects the Issues view → `test/herdr_app_keys_test.rb` `test_the_leader_map_binds_every_row` (existing, with `"; i"` added to `LEADER_MAP`).
- Without an `issues` block the tab bar shows only Files and Changes → Invariant below; check: the sandbox with a scratch copy of `right.json` without the `issues` block (still `tabs-right`) shows two panel buttons, also with `workspace.panels` set to include `issues`.
- Invariant: the cloned tabs mod is the shipped tabs mod plus exactly the hand edits, enforced by `HAND_EDITS` → `test/herdr_app_look_test.rb` `test_the_cloned_tabs_mod_differs_from_tabs_only_in_the_hand_edits`
- Invariant: the panel-body stack holds files, changes, issues in order → `test/herdr_app_look_test.rb` `test_the_panel_stack_ends_with_the_issues_panel`
- Invariant: no stowed mod holds a path import → `test/herdr_app_package_test.rb` `test_no_mod_holds_a_path_import` (existing)
- herdr-app accepts the edited cloned tabs mod → `test/herdr_app_look_test.rb` `test_herdr_app_accepts_the_cloned_tabs_mod` (existing; runs where herdr-app is installed)

Per changed file, the unit tests expected:
- `packages.conf`: `test_packages_conf_lists_issues`.
- `layouts/right.json`: `test_the_panel_stack_ends_with_the_issues_panel`.
- `mods/tabs-right/main.js`: `test_the_cloned_tabs_mod_offers_the_issues_panel_button`, `test_the_cloned_tabs_mod_differs_from_tabs_only_in_the_hand_edits`.
- `keys.json`: `LEADER_MAP` gains `"; i"`.

Test setup: static reads of tracked files; the pin test reads the shipped tabs mod at `~/.config/herdr-app/mods/tabs` and skips without it. Sandbox checks follow the sandbox constraint: `env -i`, scratch short `HERDR_APP_HOME`, own `HC_SESSION`, stopped by pid. The first sandbox start has an empty `data/issues`, which shows the icon before the issues mod first runs.

---
Domain skills applied: software-design, glossary, dependencies (third-party mod approved by the request).

## Critique

### Round 1 (codex gpt-6.1-sol, medium)

- Step 1 cannot turn the installer tests green: the task reads the whole `HERDR_APP_MODS` list, the fixture has only space-folders, and the success test expects one check call → fixed (fixture builds an upstream per entry; the success test expects a check and a link per mod; Files that change and Order of work step 1 updated)
- The `enabled` edit keeps `issues` from `workspace.panels` when the layout has no `issues` block, so the button and the restore could show an unavailable panel → fixed (the edit filters `issues` out of the shared list before the layout-gated append; the absence check sets `workspace.panels` to include `issues`)
- `; i` only selects, which contradicts the decision that both ways open the panel → fixed (verified that `keys.json` binds one command per key and no command selects and shows; the decision now states that `; i` selects and `; f` shows a hidden panel, for Etienne to confirm at the read-back)
- The checks run task 55, which Constraints reserve for Etienne, and the sandbox lacks its own `HC_SESSION` → fixed (Constraints allow task 55 with a scratch `HOME` and `HERDR_APP_MODS_DIR` only; the sandbox gets `env -i`, scratch `HERDR_APP_HOME`, own `HC_SESSION`, stop by pid)
- The checks call layout commands directly instead of clicking, and test absence with another layout → fixed (herdr-app has no click command: the check runs the button's own commands and records the click as a limitation; absence uses a scratch `right.json` copy without the block, still with `tabs-right`; restore uses two spaces with different panels)
- `herdr-app-look.md` documents one hand edit, so a re-clone would drop the Issues edits → fixed (the file joins Files that change and Order of work step 6)
- Upstream claims were not verified against a commit → fixed (Constraints record commit `15ffaad0` and the verified imports and icon path; the first sandbox start with an empty `data/issues` checks the missing icon)
