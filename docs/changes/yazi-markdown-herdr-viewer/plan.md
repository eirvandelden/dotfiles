# Plan: Markdown from yazi in a herdr-app mod pane

Author: Etienne van Delden de la Haije. Status: accepted (2026-12-19). Type: feature. Delivery: autonomous. Codex: no.

## Problem

In herdr-app, Enter on a markdown file in yazi (the Files split, `f13 f`, or the Files tab) runs `markdown-read`: glow at a fixed width of 80 columns, with each Mermaid fence drawn as text by `mermaid-show --markdown`. herdr-app panes change width all the time (focus, zoom, unzoom), and glow does not reflow: wide diagrams, tables and code blocks break or are cut, and diagrams are text, not pictures.

## Proposed outcome

Inside herdr-app, Enter on a markdown file in yazi shows the file formatted in a Markdown pane: the community mod `files-md` (from `daneb/herdr-markdown`), which reflows on every resize and draws Mermaid diagrams as pictures. One Markdown pane per yazi terminal at a time. Glow stays one key away in yazi's open menu, and stays the fallback when herdr-app is not there or refuses.

## Affected users and systems

- Etienne, reading markdown (plans, reviews, notes) from yazi in herdr-app.
- yazi config: `yazi/.config/yazi/yazi.toml` openers and `yazi/.config/yazi/bin/` scripts (live through the folded `~/.config/yazi` link, no stow).
- `packages.conf` `HERDR_APP_MODS` and install task 55, which clones and links the mod.
- herdr-app: a new mod folder `~/.config/herdr-app/mods/files-md` and its cache `~/.config/herdr-app/data/files-md` (≤100 MB).

## Constraints

- Personal repository; Delivery autonomous without Codex (Claude critiques the plan and reviews the code).
- Approved permissions (2026-12-19): add the dependency `daneb/herdr-markdown` as a mod entry (rule 11); run `install/tasks/55_install_herdr_app_mods.sh` to install it; run a live spike in the default core with throwaway files-md panes in a throwaway change space. Not approved: anything else under rules 8, 9, 11, 12, 13 — stop and ask.
- Do not vendor the mod into the `herdr-app` stow package. Never run `stow`.
- herdr-app may not load a newly linked mod folder until a restart from a plain terminal; a restart is Etienne's to do.
- The mod check (herdr-app AGENTS.md, "Read the recipe and every file"): `main.js`, `lib.js`, `cache.js`, `pictures.js` read in full, `mermaid.js` and `mermaid.bundle.js` scanned at commit a3c3705. No network (no `fetch`; web images are not loaded; web links open the browser only on a click). Runs `sh` (folder listing) and read-only `git rev-parse` / `git --no-optional-locks status`. Reads files under the focused terminal's folder only (links and images outside it are refused). Writes only its cache under `~/.config/herdr-app/data/files-md`, and deletes only its own hash-named files there. Writes the clipboard only on a click.
- The glow route (`markdown-read`) keeps its current tests green.

## In scope

- A new first markdown opener that opens the Markdown pane inside herdr-app and falls back to glow elsewhere.
- Replace behaviour: the opener closes the Markdown pane it opened earlier from the same terminal, then opens the new one.
- Direction by layout: right in `right`, down in `portrait`, right otherwise.
- yazi openers in order: Markdown pane (Enter), "Read with glow", "Open in browser".
- The mod entry `files-md=daneb/herdr-markdown:mods/files-md` in `HERDR_APP_MODS`, unpinned, with its packages.conf test.
- Two glossary terms: Markdown pane and Markdown pane address file.

## Out of scope

- Commit-SHA pins in task 55 (a later, separate change).
- Rebuilding `mermaid.bundle.js` from source.
- Any change to the mod itself, a clone of it, or an upstream issue.
- The mod's suggested key (`cmd-shift-m`) and its `keys.json`.
- Opening files outside the mod's folder formatted (the mod shows its tree then).
- Keeping the Markdown pane on its file when focus moves to a terminal in another folder.
- `markdown-browse` and `mermaid-show`.

## Acceptance criteria

- In herdr-app, layout `right`: Enter on `docs/notes.md` in the Files split opens a Markdown pane to the right of yazi showing `notes.md` formatted, with its Mermaid diagram drawn as a picture, and the keyboard focus on that pane.
- In herdr-app, layout `portrait`: the same Enter opens the Markdown pane below yazi.
- Enter on `a.md`, then on `b.md`, from the same yazi: one Markdown pane remains, showing `b.md`.
- The Markdown pane from `a.md` was closed by hand: Enter on `b.md` still opens a Markdown pane for `b.md`.
- Outside herdr-app (plain Ghostty, no `HC_TERMINAL_ID`): Enter on `notes.md` shows it in glow, Mermaid as text, as today.
- herdr-app refuses the split, or answers no pane: Enter shows the file in glow.
- In yazi's open menu (`O`) on a markdown file: "Read in a Markdown pane", "Read with glow", "Open in browser", in that order.
- A file named `my "plan" ü.md` opens in the Markdown pane (the name survives the JSON).
- After task 55 runs, `~/.config/herdr-app/mods/files-md` links into the clone of `daneb/herdr-markdown` and `herdr-app check` passes.

## Flagged concerns

None.

## Decisions

- Show markdown rendered in a native herdr-app mod pane, not through glow — the rendered route does not have to go through glow; native rendering reflows on resize and draws diagrams as pictures.
- Use the community mod `daneb/herdr-markdown`, mod folder `files-md` (agreed 2026-12-19) — read-only, no network, no browser; Mermaid through bundled beautiful-mermaid; opens one file through `pane.split {mod: "files-md", props: {file}}`.
- Keep glow (with `mermaid-show --markdown`) as the fallback outside herdr-app (agreed 2026-12-19).
- Close the branch `markdown-read-reflow` without merging (agreed 2026-12-19, done).
- A second markdown file replaces the earlier pane: the opener stores the pane id it opened per terminal, closes that pane if it still exists, then opens the new file — one reading place beside yazi, no pile-up of panes.
- Inside herdr-app, Enter always opens the Markdown pane, also for a file outside the mod's folder (the pane then shows the folder tree) — yazi is only used in herdr, so it can always open a herdr pane.
- Track upstream `master` (its default branch) with an unpinned mod entry; commit-SHA pins in task 55 come later as a separate change — keeps this change one change.
- Trust the string scan of `mermaid.bundle.js` and upstream's CI gate; no rebuild — no extra download for this change.
- Add a "Read with glow" opener inside herdr-app, after the pane opener and before the browser — glow stays one key away for a quick look.
- After Enter, the keyboard focus moves to the Markdown pane — reading first, scroll at once.
- Accept that files-md follows the focused terminal's folder (another terminal's folder shows that tree; focusing back restores the file); note it under Risks — it restores the file on return.
- The pane opens to the right of yazi in the layout `right`, below yazi in the layout `portrait` — it depends on the layout.
- Autonomous delivery without Codex — Etienne's choice for this change.
- Build design A: a new sh script `markdown-pane` as the first opener, `markdown-read` unchanged as the glow opener and the fallback — least change, every agreed behaviour covered.
- Check `portrait` live: the coordinator asks Etienne to switch to the layout `portrait` by hand during the live check — portrait verified live, not only by a stub.
- Add both glossary terms, Markdown pane and Markdown pane address file — both are new concepts the code names.
- The unpinned upstream is the riskiest point; the risk stays accepted and SHA pins stay a later change — Etienne's answer to the challenge question.

## Open questions

None.

## Design

### Domain terms

- Existing: **Files split**, **Files tab**, **herdr-app**, **herdr-app address**, **Core**, **Own core**, **Mod entry**, **PATH stub**.
- New: **Markdown pane** — the `files-md` mod pane that `markdown-pane` opens beside yazi for one markdown file. Avoid: viewer, panel, preview.
- New: **Markdown pane address file** — `${XDG_STATE_HOME:-$HOME/.local/state}/herdr-app/markdown-pane/<core>.<terminal>`, one line: the herdr-app address of the Markdown pane that this terminal of this core opened last. `<core>` is `HC_SESSION`, `default` when empty; `<terminal>` is `HC_TERMINAL_ID`. Avoid: pane record (the glossary gives it to the Agent record).

### Diagrams

Before:

```mermaid
sequenceDiagram
  participant Y as yazi
  participant R as markdown-read
  participant M as mermaid-show
  participant G as glow
  Y ->> R : Enter on a markdown file
  R ->> M : --markdown < file
  M -->> R : markdown with text fences
  R ->> G : glow -p -
```

After, one Enter:

```mermaid
sequenceDiagram
  participant Y as yazi
  participant P as markdown-pane
  participant H as herdr-app
  participant F as address file
  participant R as markdown-read
  Y ->> P : markdown-pane <file>
  alt no HC_TERMINAL_ID, herdr-app or jq
    P ->> R : exec markdown-read <file>
  else inside herdr-app
    P ->> H : ls
    H -->> P : own pane of HC_TERMINAL_ID
    P ->> H : status
    H -->> P : layout
    P ->> F : read the earlier address
    P ->> H : do pane.close a valid address (failure ignored)
    P ->> H : do pane.split own pane, files-md, props.file
    alt split answered a pane
      P ->> F : write the new address
    else no own pane, split refused or no pane answered
      P ->> R : exec markdown-read <file>
    end
  end
```

### Signatures

No Ruby class changes. Script contracts:

- `yazi/.config/yazi/bin/markdown-pane` (new, POSIX sh, about 25 lines): opens a markdown file in the Markdown pane, or in glow when it cannot.
  - Usage: `markdown-pane <file>`. Exit 0 when the pane opened; otherwise `markdown-read`'s exit status (through `exec`).
  - Reads `HC_TERMINAL_ID`, `HC_SESSION`, `XDG_STATE_HOME`, `PATH` (`herdr-app`, `jq`).
  - Guard: `HC_TERMINAL_ID` set, `herdr-app` and `jq` on PATH; else `exec "$(dirname "$0")/markdown-read" "$file"`.
  - Own pane: `herdr-app ls | jq` finds the row whose `terminal` equals `HC_TERMINAL_ID` (outside the `default` core, compare the part after the last `/`) and takes its `pane`. No row: `exec markdown-read`. The split always names this pane, because an implicit split takes the window's focused pane, which need not be yazi.
  - Direction: `herdr-app status | jq -r '.layout // empty'`; `portrait` → `down`, anything else or a failed status → `right`.
  - Close: `herdr-app do pane.close "$(jq -cn --arg p "$old" '{pane:$p}')"`, output and exit status ignored, only when the address file content matches `^([A-Za-z0-9._-]+/)?p[0-9a-f]+$`. `pane.close` without a pane closes the focused pane, so an empty or garbled file must never reach it.
  - Split: `herdr-app do pane.split "$(jq -cn --arg p "$own" --arg d "$dir" --arg f "$file" '{pane:$p, direction:$d, mod:"files-md", props:{file:$f}}')"`. The path never enters JSON by string interpolation.
  - Success (exit 0 and a non-empty `.pane`): write `.pane` to the address file (folders made first); exit 0.
  - Failure (non-zero exit, or exit 0 with no `.pane`): `exec markdown-read "$file"`.
  - Focus: no `pane.focus` call when the spike (order of work, step 4) shows that the split gives the new pane the keyboard. Otherwise the script adds `herdr-app do pane.focus '{"pane": <new>}'` after the split, with its own test.
- `yazi/.config/yazi/yazi.toml`: a new first `[[opener.markdown]]` with `run = '"$HOME/.config/yazi/bin/markdown-pane" %s1'`, `block = true`, `desc = "Read in a Markdown pane"`. The glow and browser openers stay as they are, in that order.
- `packages.conf`: `files-md=daneb/herdr-markdown:mods/files-md` in `HERDR_APP_MODS`, no pin.

Not checked: the change adds no Ruby production code; new test methods carry inline RBS like their neighbours.

### Complexity

- Outside herdr-app: one `command -v` check, then today's glow path.
- Inside herdr-app: one `herdr-app ls`, one `herdr-app status`, at most one `pane.close`, one `pane.split`, at most one `pane.focus`, and four or five `jq` runs: a fixed number of processes per Enter, whatever the file size or the number of earlier opens. The script never reads the file; the mod does.

### Invariants

1. The yazi opener never starts glow when the pane opened — `markdown-pane` exits 0 after a split that answered.
2. A missing herdr-app, a missing jq, no `HC_TERMINAL_ID` or a refused split always shows the file in glow — the guard and the `exec markdown-read` after a failed split.
3. One terminal of one core keeps at most one Markdown pane open through `markdown-pane` — the close before each split.
4. `markdown-pane` never closes a pane that another terminal or core opened — the address file name is `<core>.<terminal>`.
5. The split request is valid JSON for any file name — `jq --arg` builds it.
6. The split goes down only in the layout `portrait` — one `case` in the script.
7. `markdown-pane` never sends `pane.close` without a valid pane address, so it never closes yazi itself — the address pattern check.
8. The split always targets the pane of `HC_TERMINAL_ID`, never the window's focused pane — the explicit `pane` from `herdr-app ls`.

### Alternatives

- A (chosen), least change: new `markdown-pane` sh script; `markdown-read` untouched.
- B, fewest files: a `--pane` flag on `markdown-read`, the address in an `hc label` on the yazi terminal. Rejected: one script with two jobs behind a flag, and it depends on `hc label` overwriting a key, which is not documented.
- C, most robust: Ruby `markdown-open` with four classes, a 3 s timeout, an `herdr-app ls` guard before the close, atomic writes, about 40 tests. Rejected: about four times the code for failure paths the agreed behaviour already covers by falling back to glow. Pane addresses are 32-hex random ids, so a reused address is not a real risk.

## Design decisions

- The address file is keyed by core and terminal, not by terminal alone (borrowed from C): two cores can hold the same terminal address.
- A failed `herdr-app status` means `right`, not glow: the layout only picks a direction.
- No timeout on `herdr-app`: a hung herdr-app hangs yazi's opener, as any blocking opener would. Accepted to keep the script short.
- The coordinator never switches the layout itself: Etienne switches to `portrait` by hand when asked, and back afterwards.

## Integration points

- herdr-app CLI: `herdr-app ls`, `herdr-app status`, `herdr-app do pane.close`, `herdr-app do pane.split`, `herdr-app do pane.focus` (JSON argument form; prints JSON, exits 1 on error).
- The mod `files-md` at upstream `master` (reviewed at a3c3705): `props.file` is resolved against the folder of the focused terminal; a path outside it is ignored.
- yazi opener config (`[[opener.markdown]]`, `%s1`, `block`).
- Install task 55 and its test fixture: `run_task` reads the real `packages.conf`, so the fixture needs a bare `daneb/herdr-markdown` repository.

## Files that change

- `yazi/.config/yazi/bin/markdown-pane` — new opener script, executable.
- `yazi/.config/yazi/yazi.toml` — the new first markdown opener.
- `packages.conf` — the `files-md` mod entry.
- `test/yazi_markdown_pane_test.rb` — new: the script's behaviour through PATH stubs for `herdr-app` and `glow` (real `jq` on PATH).
- `test/yazi_column_test.rb` — the opener order; `test_the_shared_config_reads_markdown_through_markdown_read` becomes `test_the_shared_config_offers_glow_through_markdown_read`.
- `test/herdr_app_mods_install_test.rb` — a bare `daneb/herdr-markdown` in `make_upstream`, the `files-md` link in the expected check list, and `test_packages_conf_lists_files_md`.
- `GLOSSARY.md` — Markdown pane and Markdown pane address file, after acceptance (own commit).
- `agents/.agents/skills/dotfiles-maintenance/references/herdr-app-cores.md` — "`space-folders` is not his and stays unpinned" becomes "`space-folders` and `files-md` are not his and stay unpinned".

## Order of work

1. Write `test_inside_herdr_app_the_file_opens_in_a_files_md_pane`, run it, watch it fail (no script yet).
2. Add the mod entry to `packages.conf` with `test_packages_conf_lists_files_md` and the install-test fixture edits; run `bin/test test/herdr_app_mods_install_test.rb`.
3. Install only the `files-md` entry: source `install/utils.sh` and run `install_herdr_app_mods 'files-md=daneb/herdr-markdown:mods/files-md'`, the function task 55 runs (approved as running task 55; this keeps `space-folders` where it is). If `herdr-app check` fails or the running herdr-app does not load the new mod, stop with `Decision needed:` (a restart is Etienne's).
4. Spike in a throwaway change space of the default core (approved). Make one tab with two terminals in different folders, the second the caller; put the file only under the caller's folder. Focus the caller with `pane.focus {terminal}`, then run `herdr-app do pane.split` with an explicit `pane` (the caller's, from `herdr-app ls`), `files-md` and an absolute `props.file`. Record: the reply JSON shape; which folder the mod resolves `props.file` against; whether the new pane takes the keyboard (type a key, see where it lands); what `pane.close` answers for a closed pane; and what `pane.split` with `mod: "files-md-nonexistent"` answers. If the file does not show in the common case, or the mod pane cannot take the keyboard even after `pane.focus {pane}`, stop with `Decision needed:`.
5. Write `markdown-pane`; make the Proof tests pass one at a time.
6. Add the opener to `yazi.toml` with the opener order test.
7. Run `shellcheck` on `markdown-pane`, `rubocop` on the touched tests, then `bin/test`.
8. Live check in the throwaway change space, as a human does it: open a real Files split (`herdr-app-follow yazi-column`) and drive it with keys sent to its terminal (`hc send`), or ask Etienne to press the keys when sending keys fails. Press Enter on a markdown file with a Mermaid fence, then on a second file, then once more after closing the pane by hand; open the `O` menu and read the opener order; press Enter on `my "plan" ü.md`. Take a `herdr-app shot` of the Markdown pane beside the Files split and record its width; when it is too narrow to read a diagram, stop with `Decision needed:`. Record each with `delivery-evidence record --kind check`. Then ask Etienne to switch to the layout `portrait` by hand and run it once more; it must open below. When `layouts/portrait.json` still dangles, record that as a limitation instead. Record the installed upstream commit (`git -C ~/.local/share/herdr-app-mods/daneb/herdr-markdown rev-parse HEAD`) in the evidence.
9. Close the throwaway change space and its panes.

## Risks

- The mod's folder follows focus: focusing a terminal in another folder shows that folder's tree; focusing back restores the file (accepted).
- Which folder the mod resolves `props.file` against right after a split (the yazi terminal, or the tab's first terminal once focus moved to the mod) is unverified until the spike; the order of work stops there if the common case fails.
- A file outside the mod's folder opens a Markdown pane that shows only the tree (accepted).
- Each `f13 f` starts a new yazi terminal with its own address file, so a Markdown pane from an earlier, closed Files split stays open and a new Enter opens a second one; address files of ended terminals stay behind (one short line each). Accepted: the replace behaviour is per terminal, as agreed.
- The Files split is narrow, and splitting it right halves it: the Markdown pane may be too narrow to read. Step 8 measures it.
- Unpinned upstream (Etienne's riskiest point): each install run fast-forwards to unreviewed upstream code that runs `sh` and `git`, and a change to `props.file` can break Enter silently; glow takes over only when the split itself fails. Accepted; SHA pins are a later change. The evidence records the reviewed and installed commit.
- `block = true` on the first opener: yazi hides its screen for a moment on each Enter, also when the pane opens. Needed so the glow fallback owns the terminal.
- `~/.config/herdr-app/layouts/portrait.json` is a dangling link today; while it dangles, the live `portrait` check is a recorded limitation.
- herdr-app does not reload a symlinked mod folder: loading the new mod may need a herdr-app restart, which is Etienne's.
- Rejected routes (brainstorm): glow `-w 0` with `less --wordwrap`, a fixed width from `stty size`, `glow -t -w 500`, glow inline images, and the mods `ryanthedev/herdr-md`, `bborrero14/herdr-file-preview`, `azaeldrm/harns`, `Sooodx/herdr-file-md`.

## Proof

- Layout `right`: Enter opens a Markdown pane to the right with the file → `test/yazi_markdown_pane_test.rb` `test_inside_herdr_app_the_file_opens_in_a_files_md_pane`, `test_the_right_layout_splits_right`; live → check: step 8, recorded with `delivery-evidence`.
- Layout `portrait`: the pane opens below → `test/yazi_markdown_pane_test.rb` `test_the_portrait_layout_splits_down`; live → check: step 8, after Etienne switches the layout.
- A second file leaves one pane showing it → `test/yazi_markdown_pane_test.rb` `test_a_second_file_closes_the_earlier_pane_first`; live → check: step 8.
- The earlier pane closed by hand: the next file still opens → `test/yazi_markdown_pane_test.rb` `test_a_failed_close_still_opens_the_new_pane`; live → check: step 8.
- Outside herdr-app: glow, Mermaid as text → `test/yazi_markdown_pane_test.rb` `test_outside_herdr_app_the_file_goes_to_glow`, `test_without_herdr_app_on_path_the_file_goes_to_glow`; existing `test/yazi_markdown_test.rb` `test_read_*` stay green.
- herdr-app refuses the split, or answers no pane: glow → `test/yazi_markdown_pane_test.rb` `test_a_failed_split_shows_the_file_in_glow`, `test_a_split_without_a_pane_address_shows_the_file_in_glow`.
- No jq: glow → `test/yazi_markdown_pane_test.rb` `test_without_jq_the_file_goes_to_glow`.
- Open menu order → `test/yazi_column_test.rb` `test_the_shared_config_lists_the_markdown_openers_in_order`.
- A name with quotes, spaces and ü reaches the mod intact → `test/yazi_markdown_pane_test.rb` `test_a_path_with_quotes_and_spaces_reaches_the_mod_intact`.
- The mod installs and loads → `test/herdr_app_mods_install_test.rb` `test_packages_conf_lists_files_md`; check: step 3, `herdr-app check` through task 55.
- Focus lands on the Markdown pane → check: step 4 spike and step 8, recorded with `delivery-evidence`.
- Invariant: each terminal of each core closes only its own pane, enforced by the address file name → `test/yazi_markdown_pane_test.rb` `test_each_terminal_closes_only_its_own_pane`, `test_the_same_terminal_in_two_cores_keeps_two_addresses`.
- Invariant: a failed status splits right → `test/yazi_markdown_pane_test.rb` `test_a_failed_status_splits_right`, `test_any_other_layout_splits_right`.
- Invariant: no close without a valid address, enforced by the address pattern check → `test/yazi_markdown_pane_test.rb` `test_an_empty_or_invalid_address_file_closes_nothing`.
- Invariant: the split targets the own pane, enforced by the `herdr-app ls` lookup → `test/yazi_markdown_pane_test.rb` `test_the_split_targets_the_pane_of_the_own_terminal`, `test_a_terminal_herdr_app_does_not_list_goes_to_glow`.

Per changed file:

- `yazi/.config/yazi/bin/markdown-pane`: every test above in `test/yazi_markdown_pane_test.rb`, plus `test_the_split_focuses_the_new_pane` only when step 4 shows the split does not give it the keyboard.
- `yazi/.config/yazi/yazi.toml`: `test_the_shared_config_lists_the_markdown_openers_in_order`, `test_the_shared_config_offers_glow_through_markdown_read`.
- `packages.conf`: `test_packages_conf_lists_files_md`.

Test setup: PATH stubs in a temp `bin`: a `herdr-app` stub that logs each call as JSON lines and answers `ls` with one row for the stub terminal, `status` with `{"layout":"$STUB_LAYOUT"}`, `do pane.split` with `{"pane":"p<n>"}` or `{"error":"x"}` and exit 1, `do pane.close` with `STUB_CLOSE_STATUS`; the existing `GLOW_STUB`; `MERMAID_SHOW` pointed at a stub. The real `jq` is linked alone into the temp `bin`; PATH is that `bin`, then `/bin` and the few `/usr/bin` tools the script needs, linked one by one, never `/opt/homebrew/bin` (it holds the real `herdr-app` and `glow`). Every test sets `HC_TERMINAL_ID`, `HC_SESSION` and `XDG_STATE_HOME` on purpose, or unsets them, so a test run inside herdr-app never reaches the live window.

---
Domain skills applied: software-design, diagrams, glossary, dotfiles-maintenance (stow and install rules).

## Critique

### Round 1 (Claude, claude -p --model opus)

- The test PATH would reach the real herdr-app and glow in /opt/homebrew/bin, and inherited HC_TERMINAL_ID and HC_SESSION would reach the live window → fixed (Test setup links the real jq alone into the temp bin, never puts /opt/homebrew/bin on PATH, and sets or unsets HC_TERMINAL_ID, HC_SESSION and XDG_STATE_HOME in every test)
- An implicit pane.split splits the window's focused pane, not yazi's pane (confirmed by `herdr-app commands`) → fixed (the script finds its own pane in `herdr-app ls` and names it in the split; no row means glow; invariant 8 and two tests added; the spike names the pane too)
- A spike with one terminal cannot show which folder the mod resolves props.file against → fixed (step 4 uses two terminals in different folders, the caller second, the file only under the caller's folder)
- Nothing follows when the split does not give the new pane the keyboard; files-md is not focusable → fixed (step 4 tests where a typed key lands; the script adds pane.focus with its own test when needed; no keyboard even then is a Decision needed)
- A split with exit 0 and no .pane would show nothing → fixed (treated as a failed split: glow; test renamed to test_a_split_without_a_pane_address_shows_the_file_in_glow)
- An empty or garbled address file could make pane.close close the focused pane, yazi itself → fixed (close only for an address matching the pane pattern; invariant 7 and test_an_empty_or_invalid_address_file_closes_nothing)
- The live check bypassed yazi's opener config, the O menu and the quoting through yazi → fixed (step 8 drives a real Files split with keys, or asks Etienne to press them)
- The example "the mod is missing" for a refused split was not verified → fixed (the criterion no longer names an example; step 4 records what a split with an unknown mod answers)
- Running all of task 55 would also fast-forward space-folders → fixed (step 3 installs only the files-md entry through install_herdr_app_mods)
- The upstream default branch is master, not main → fixed (Decisions and Integration points say master)
- Each new Files split has a new terminal, so Markdown panes from closed Files splits stay and address files pile up → fixed (named in Risks as accepted; keying on the tab is dismissed because the agreed replace behaviour is per terminal)
- No test for a missing jq → fixed (test_without_jq_the_file_goes_to_glow in Proof)
- The Markdown pane beside a narrow Files split may be too narrow → fixed (step 8 takes a shot and records the width; too narrow is a Decision needed; named in Risks)
- In scope said one glossary term, and a yazi_column test name would no longer describe the first opener → fixed (two terms; the test becomes test_the_shared_config_offers_glow_through_markdown_read)
