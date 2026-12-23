# Plan: Retire the right layout for landscape

Author: Claude (Opus 5.5) with Etienne. Status: accepted (2026-12-23). Type: chore. Delivery: autonomous. Codex: no.

## Problem

Etienne's herdr-app setup still installs and binds the `right` layout from `eirvandelden/herdr-right-sidebar-layout`. Plan 3 shipped `landscape` in `eirvandelden/herdr-portrait-layout` as its replacement for the laptop. Today the dotfiles do not install `landscape`, `f13 l` switches nothing, and `landscape` has none of the laptop look (`pane_gaps` 4, `sheet_margin` 0) that `right` has. The docs still tell a new machine to switch to `right`.

## Proposed outcome

Two layouts remain: `portrait` (desk, portrait monitor) and `landscape` (laptop), both from `eirvandelden/herdr-portrait-layout`. `f13 l` switches between them. `landscape` carries the old `right` look. Nothing in the dotfiles installs, binds or documents `right` any more. On Etienne's Mac the old `right` links and clone are gone, after no window shows `right`.

## Affected users and systems

- Etienne, on the Mac (desk and laptop) and on SteamOS, where herdr-app also runs.
- `packages.conf` (`HERDR_APP_LAYOUTS`), the install task `install/tasks/55_install_herdr_app_mods.sh` (unchanged code, new input).
- `herdr-app/.config/herdr-app/keys.json` and `settings.json` (stowed from the main checkout).
- Tests: `test/herdr_app_mods_install_test.rb`, `test/herdr_app_keys_test.rb`, the comment in `test/herdr_app_look_test.rb`.
- Docs: `agents/.agents/skills/dotfiles-maintenance/SKILL.md`, its `references/herdr-app-cores.md` and `references/herdr-app-look.md`.

## Constraints

- No new permissions: no gems, packages, system tools, migrations or deploy files.
- `space-folders` (`jankeesvw/herdr-space-folders` in `HERDR_APP_MODS`) stays installed: `folder-bar`'s right-click folder menu opens it.
- The stock `agents` mod in `~/.config/herdr-app/mods/agents` is not ours: it stays.
- One repository has one pin across both arrays (`herdr_app_pins_agree`). `portrait` and `landscape` are both unpinned, so they agree.
- `install_herdr_app_layouts` handles two entries from one repository: the second sync is a no-op, and it relinks the same mods. It runs `herdr-app check` once per entry per mod, so each `folder-bar`, `pane-header` and `tabs-bottom` link is checked twice. That is harmless and stays.
- Key syntax `command:arg` fills a command's first argument. `herdr-app commands` lists `layout.switch` with one argument, `name`, so `layout.switch:landscape` names the layout.
- Never send a command to Etienne's herdr-app window and never restart herdr-app from a Claude shell: the layout switch and any restart are Etienne's steps.
- Never modify symlinks except as Etienne asked: here he asked Claude to trash the old `right` links and clone once, on this Mac, after he confirms no window shows `right`. Use `trash`, never `rm`.
- Etienne's main checkout has uncommitted local edits (`settings.json` `space_marks`, and others). Never commit them.
- The dotfiles repository is public: grep every diff for work references before committing.
- The installer does not prune links of a retired entry; this plan does not change that.

## In scope

1. `packages.conf`: `HERDR_APP_LAYOUTS` becomes `portrait=eirvandelden/herdr-portrait-layout` and `landscape=eirvandelden/herdr-portrait-layout`. The `right=` entry goes.
2. `keys.json`: the `layout:right` section goes. `layout:portrait` gains `"f13 l": "layout.switch:landscape"`. A new `layout:landscape` section holds `"f13 l": "layout.switch:portrait"`. The global `ctrl-shift-l` and `cmd-shift-l` (`layout.switch`, the stock chooser) stay.
3. `settings.json`: `layouts.right` goes. `layouts.landscape` gets `pane_gaps: "4"` and `sheet_margin: "0"`.
4. Tests updated so they pin the new state (see Proof).
5. Docs: every mention of `right` as a layout in the dotfiles-maintenance skill and its references is rewritten for `portrait` and `landscape`. That covers the once-per-machine switch (now `landscape` on the laptop, `portrait` at the desk), the pin list, the old-folders note, the note on the six space keys `f13 ]`, `f13 [`, `cmd-alt-]`, `cmd-alt-[`, `ctrl-alt-cmd-]` and `ctrl-alt-cmd-[` (now the global stock `space.next`/`space.prev`), and the sandbox look check (now `landscape.json` and the portrait repository's mods).
6. On this Mac, after the PR is verified: one install-task run from the worktree, which links `landscape.json`; then one `trash` of `~/.config/herdr-app/layouts/right.json`, `~/.config/herdr-app/mods/pane-right`, `~/.config/herdr-app/mods/tabs-right` and `~/.local/share/herdr-app-mods/eirvandelden/herdr-right-sidebar-layout`, only after Etienne confirms no window shows `right`.

## Out of scope

- Archiving the `eirvandelden/herdr-right-sidebar-layout` GitHub repository, and Etienne's `~/Developer/herdr-right-sidebar-layout` checkout. A follow-up, by hand.
- Installer pruning of links into a clone no entry names.
- The old links on SteamOS: Etienne trashes them there with the command from the docs.
- `panes.rb` `DOWNWARD_LAYOUTS`: `landscape` splits right, the default. `test_open_in_another_layout_keeps_a_column_pane_right` already pins `landscape`.
- A pin or release tag for `herdr-portrait-layout`.
- A `window_strip` or other option for `landscape` beyond the two values of `right`.
- The stock `agents` mod and the `space-folders` mod.
- The glossary: `Row`, `Layout entry` and `Shown layout` stay true; no new term.

## Acceptance criteria

- A fresh install links `layouts/portrait.json` and `layouts/landscape.json`, both into the `herdr-portrait-layout` clone, and links `folder-bar`, `pane-header` and `tabs-bottom`; it links no `right.json`, `tabs-right` or `pane-right`.
- `packages.conf` lists exactly `portrait=eirvandelden/herdr-portrait-layout` and `landscape=eirvandelden/herdr-portrait-layout` as layouts.
- In `portrait`, `f13 l` switches to `landscape`; in `landscape`, `f13 l` switches to `portrait`.
- `keys.json` has no `layout:right` section; `f13 ]` and `f13 [` step spaces with the stock `space.next`/`space.prev` in every layout.
- In `landscape`, the panes have 4 px gaps and no sheet margin, as `right` had. The window strip is new on the laptop: `landscape` shows it by default, and `right` had none.
- No file in the dotfiles names `right` as a layout, `herdr-right-sidebar-layout`, `tabs-right` or `pane-right`, except the docs line that names the old links to trash on another machine.
- After Etienne confirms no window shows `right`, this Mac has no `layouts/right.json` link, `pane-right`, `tabs-right` or `herdr-right-sidebar-layout` clone, and the items sit in the macOS Trash. herdr-app's own saved state `layouts/.state/right.json` stays, as the orphan `.state/combined.json` already does.

## Decisions

From the project brainstorm and plan 3's interview:

- Two layouts, `portrait` (desk) and `landscape` (laptop) — a layout option cannot change the layout tree.
- `landscape` replaces `right` ("yes, replace it") — retiring `right` is this plan.
- "follow the layout!" — new panes open down in `portrait`, right in `landscape`.
- The switch key is `f13 l`, in `layout:portrait` and `layout:landscape` — free today, mnemonic "layout".
- `layouts.landscape` gets the values of `right` (`pane_gaps: "4"`, `sheet_margin: "0"`) — Etienne's laptop look moves over.
- Use herdr-app's stock layout switcher; no own switch command or palette entry — the stock palette already lists every layout.

From this interview (2026-12-23):

- Deliver autonomously without Codex — same flow as plans 2 and 3, lower token cost.
- "you trash them this once": Claude trashes the old `right` links and clone on this Mac, once, instead of installer pruning — a one-off retirement needs no installer code.
- Claude runs the trash only after Etienne confirms no window shows `right` — no window ever loses its shown layout.
- Leave archiving `herdr-right-sidebar-layout` out of this plan — the dotfiles change stays self-contained, with no outward action.
- Drop the `layout:right` section — `space-folders.next`/`prev` do nothing without the space-folders list; the global stock bindings take over.
- Claude runs the install task on this Mac before the trash — `landscape` is ready before `right` goes; one confirmation covers both.

## Open questions

None.

## Design

### Domain terms

Layout entry, Shown layout, Pin (GLOSSARY.md). `portrait` and `landscape` are layout names, not new terms.

### Diagrams

Not affected: no object changes; configuration and tests only.

### Signatures

Not affected: no Ruby or shell code changes.

### Complexity

Not affected: the install task clones one repository fewer.

### Invariants

- One repository, one pin: enforced by `herdr_app_pins_agree` in `install/utils.sh`, proved by the existing pin tests.
- Every `layout:<name>` section, and every `layout.switch:<name>` target, names a layout that `packages.conf` installs or herdr-app ships (`main`, `terminals`, `win98`): proved by a new keys test.

### Alternatives

- One layout with an orientation option — rejected: options cannot change the layout tree.
- Keep `right` beside `landscape` — rejected: Etienne chose replace.
- Installer prunes retired links — rejected: a one-off retirement; Claude trashes them once.
- Move the space-folders keys into both new layouts — rejected: the commands do nothing there.

## Design decisions

- The global `ctrl-shift-l` / `cmd-shift-l` chooser stays: the brainstorm decided to use the stock switcher, and `f13 l` adds a direct toggle.
- The pinned-layout test path no longer comes from `packages.conf` (no layout is pinned). A function-level test with an explicit pinned entry keeps it covered.
- The install-test fixture for `herdr-portrait-layout` gains `layouts/landscape.json`; the `herdr-right-sidebar-layout` fixture goes.

## Integration points

- `eirvandelden/herdr-portrait-layout` main at bfe8ba7 or later ships `layouts/landscape.json`. The local clone at `~/.local/share/herdr-app-mods/eirvandelden/herdr-portrait-layout` is at e9e3823, without it; the next install run fast-forwards it.
- herdr-app reads `keys.json` sections named `layout:<name>` while that layout shows, and `settings.json` `layouts.<name>` for its options.
- Stow links `keys.json` and `settings.json` from the main checkout, so the live keys change only after merge.

## Files that change

- `packages.conf` — the `HERDR_APP_LAYOUTS` entries.
- `herdr-app/.config/herdr-app/keys.json` — drop `layout:right`, add the two `f13 l` bindings.
- `herdr-app/.config/herdr-app/settings.json` — `layouts.right` becomes `layouts.landscape`.
- `test/herdr_app_mods_install_test.rb` — portrait-repo fixture with both layouts, expectations for two layouts, a pinned-layout function test; the right fixture goes.
- `test/herdr_app_keys_test.rb` — replace `test_layout_right_binds_the_space_keys_to_space_folders` with the `f13 l` tests and the section-names-a-layout test.
- `test/herdr_app_look_test.rb` — the header comment.
- `agents/.agents/skills/dotfiles-maintenance/SKILL.md`, `references/herdr-app-cores.md`, `references/herdr-app-look.md` — rewritten mentions of `right`.

## Order of work

1. Update `test/herdr_app_mods_install_test.rb` and `test/herdr_app_keys_test.rb` for the new state; run them and watch them fail on the old config.
2. Change `packages.conf`; run the install test green. Keep `install/utils.sh` unchanged: each portrait mod is checked twice, once per entry.
3. Change `keys.json`; run the keys test green.
4. Change `settings.json`; run `test/herdr_app_look_test.rb` and the settings checks green.
5. Rewrite the docs and the look-test comment; `` rg -n 'herdr-right-sidebar-layout|tabs-right|pane-right|layout:right|right\.json|--name right|right sidebar|right layout|`right`|"right": \{' --hidden --glob '!.git/**' --glob '!docs/changes/**' `` shows only the trash line.
6. Run `bin/test` (or `env -u FPATH bin/test -j 2` under load), rubocop, shellcheck, yamllint and markdownlint (`lefthook run pre-commit`).
7. Verify against real data in a scratch home: run the install task with the short home `HERDR_APP_HOME=/tmp/hac4h` (a link to a scratchpad folder, as `herdr-app-look.md` says, because a long socket path fails `herdr-app check`) and `HERDR_APP_MODS_DIR` under the scratchpad; check that `landscape.json` and `portrait.json` link and `herdr-app check` passes. Then start the sandbox on that same home (the `herdr-app-look.md` steps), with the worktree's `keys.json`, `settings.json` and `themes/` copied in. `herdr-app do layout.switch --name landscape`, then `herdr-app status` names `landscape` and shows no errors; press `f13 l` in the sandbox window only, if a documented way exists, and see `status` name `portrait`; without one, the keys test and the `command:arg` rule stand as proof and the PR body says so. Stop the sandbox by its pid.
8. Record the evidence, review, deliver the draft PR.
9. Run `install/tasks/55_install_herdr_app_mods.sh` from the worktree on this Mac. It reads the worktree's `packages.conf`, fast-forwards the unpinned clones (`herdr-portrait-layout`, `herdr-space-folders`), adds the `landscape.json` link and leaves the `right` links alone. A failed check stops here and goes to Etienne.
10. Ask Etienne (AskUserQuestion) to switch every window away from `right` (restarting herdr-app from a plain terminal if the new layout does not show), then run one `trash` of the four paths, and confirm with `ls`. The question names the two effects until merge: `landscape` shows its default look and has no `f13 l` until main holds the change, and an install run from the main checkout before the merge relinks `right`.

## Risks

- `layout.switch:landscape` might not pass the name. Mitigation: the sandbox check in step 7; the object form `{"command": "layout.switch", "args": {"name": "landscape"}}` is the fallback.
- On this Mac the live `landscape.json` link appears only after an install run; until then `f13 l` in `portrait` finds no `landscape`. Claude's install run in step 9 fixes it before the trash.
- The install run in step 9 also fast-forwards the unpinned `herdr-space-folders` clone. That is the normal install behaviour; a failed `herdr-app check` names the rollback and stops the step.
- Etienne's uncommitted `settings.json` edit in the main checkout may conflict with the `layouts` change on pull. `/finish` surfaces it; nothing in this plan touches his edit.
- Trashing while a window still shows `right` breaks that window. Mitigation: the trash waits for his confirmation.
- The six space keys `f13 ]`, `f13 [`, `cmd-alt-]`, `cmd-alt-[`, `ctrl-alt-cmd-]` and `ctrl-alt-cmd-[` now follow Herdr's own space order, not the drawn folder order. Accepted by dropping the section.
- The trash runs before the merge. Until the merge, the stowed `keys.json` and `settings.json` from main have no `layout:landscape` and no `layouts.landscape`, so `landscape` shows its default look (no gaps, margin 8) without `f13 l`. An install run from the main checkout in that window clones `herdr-right-sidebar-layout` again and relinks the three `right` paths; the trash would then need repeating. Mitigation: step 10's question tells Etienne both, and he runs no install from main before `/finish`.

## Proof

- A fresh install links both layouts and their mods, no right links → `test/herdr_app_mods_install_test.rb` `test_the_task_clones_and_links_a_missing_mod` (its exact sorted check list holds `folder-bar`, `pane-header` and `tabs-bottom` twice each, and no right mods), `test_a_fresh_install_links_the_portrait_and_landscape_layouts` (replaces `test_a_layout_links_its_json_and_each_mod_folder` and `test_a_fresh_install_links_the_portrait_layout`, and keeps the `golden-ratio` link assertion)
- `packages.conf` lists exactly portrait and landscape → `test/herdr_app_mods_install_test.rb` `test_packages_conf_defines_herdr_app_layouts`
- `f13 l` switches between the two → `test/herdr_app_keys_test.rb` `test_f13_l_switches_portrait_to_landscape` (asserts the `layout:portrait` key set is exactly `f13 f`, `f13 g`, `f13 i`, `f13 l`), `test_f13_l_switches_landscape_to_portrait` (asserts `section("layout:landscape") == { "f13 l" => "layout.switch:portrait" }`)
- No `layout:right`; the six space keys are global stock in every layout → `test/herdr_app_keys_test.rb` `test_every_layout_section_names_an_installed_layout`, the whole-section assertions of the two `f13 l` tests, plus the existing global-section tests
- `landscape` carries the right look → check: `ruby -rjson -e 'p JSON.parse(File.read("herdr-app/.config/herdr-app/settings.json"))["layouts"]'` shows `landscape` with `pane_gaps` "4" and `sheet_margin` "0", and no `right`
- No dotfiles file names the retired layout → check: the `rg` of step 5
- The old links are gone on this Mac → check: `ls ~/.config/herdr-app/layouts ~/.config/herdr-app/mods ~/.local/share/herdr-app-mods/eirvandelden` after the trash
- Invariant: one repository, one pin, enforced by `herdr_app_pins_agree` → existing pin tests in `test/herdr_app_mods_install_test.rb`
- Invariant: every `layout:<name>` section names an installed or stock layout → `test/herdr_app_keys_test.rb` `test_every_layout_section_names_an_installed_layout`

Per changed file, the unit tests expected:

- `test/herdr_app_mods_install_test.rb`: `test_a_pinned_layout_checks_out_its_tag_detached` (function-level, explicit `landscape=<portrait repo>@0.1.0`), `test_a_second_layout_run_changes_nothing` on the portrait clone, `test_a_layout_runs_the_check_on_each_mod_link` on `folder-bar`/`pane-header`/`tabs-bottom`, the foreign-file refusal on `landscape.json`, and the foreign-folder refusal on `folder-bar`, which asserts `layouts/portrait.json` is not a link (the first entry, `portrait`, dies at `folder-bar` before any layout link exists).
- `test/herdr_app_keys_test.rb`: the three named above. A `SHIPPED_LAYOUTS` constant (`main`, `terminals`, `win98`, with a herdr-app version comment, like `SHIPPED_MODS`) plus the names read from `HERDR_APP_LAYOUTS` the way `read_installed_mods` reads the mods give the allowed set.

Test setup: the existing bare-repo fixtures; the portrait fixture gains `layouts/landscape.json` and a `0.1.0` tag for the pinned-layout test; the right fixture and `LAYOUT` constant go.

---
Domain skills applied: dotfiles-maintenance, glossary.

## Critique

### Round 1 (claude -p --model opus)

- The trash before merge can be undone by an install run from main, and `landscape` lacks its look and `f13 l` until merge → fixed (both effects in Risks and in step 10's question; the timing stays as Etienne decided)
- Step 7 runs `herdr-app check` under a long scratchpad home, which fails on the socket path → fixed (step 7 uses `HERDR_APP_HOME=/tmp/hac4h` and reuses it for the sandbox)
- The foreign-folder refusal test would pass vacuously with `layout_link` on `landscape.json` → fixed (Proof: it asserts `layouts/portrait.json` is not a link)
- The exact check list must hold each portrait mod twice, or an implementer may dedupe the installer → fixed (Proof and step 2 state the double check and an unchanged `install/utils.sh`)
- `test_a_layout_links_its_json_and_each_mod_folder` has no stated fate and holds the only `golden-ratio` readlink → fixed (Proof: folded into the new fresh-install test, `golden-ratio` assertion kept)
- The section-names-a-layout test has no source for herdr-app's stock layouts → fixed (Proof: `SHIPPED_LAYOUTS` plus names from `HERDR_APP_LAYOUTS`; `layout.switch` targets checked too)
- No test stops a layout section from overriding the space keys → fixed (Proof: the two `f13 l` tests assert the whole section)
- The step 5 `rg` misses "right sidebar" in `SKILL.md` and `"right": {` in `settings.json` → fixed (pattern widened, `docs/changes` excluded)
- Dropping `layout:right` returns six keys to stock, not two → fixed (In scope item 5 and Risks name all six)
- `layouts/.state/right.json` and the new window strip are left unsaid → fixed (acceptance says the state file stays and the strip is new on the laptop; decided values unchanged)
