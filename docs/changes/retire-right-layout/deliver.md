# Delivery account: retire-right-layout

## Behaviour delivered

- `packages.conf` installs two layouts, `portrait` and `landscape`, both from `eirvandelden/herdr-portrait-layout`. The `right` entry and its repository `herdr-right-sidebar-layout` are gone.
- `keys.json`: `f13 l` switches `portrait` to `landscape` (`layout:portrait`) and back (new `layout:landscape`). The `layout:right` section is gone, so the six space keys (`f13 ]`, `f13 [`, `cmd-alt-]`, `cmd-alt-[`, `ctrl-alt-cmd-]`, `ctrl-alt-cmd-[`) use the global stock `space.next`/`space.prev` in every layout. The stock chooser (`ctrl-shift-l`, `cmd-shift-l`) stays.
- `settings.json`: `layouts.right` became `layouts.landscape` with `pane_gaps` "4" and `sheet_margin` "0".
- Docs: the dotfiles-maintenance skill, `herdr-app-cores.md` and `herdr-app-look.md` describe `portrait` and `landscape`. The only remaining mention of the old layout is the trash line for old links on another machine.

## Evidence

- Tests: `env -u FPATH bin/test -j 2`, 131 files, 0 failed (fresh at e475d6d9). The new tests failed on the old config first.
- Lint: `lefthook run pre-commit --all-files`, all green (fresh at e475d6d9).
- Check `landscape-install`: the install task against GitHub, in the short scratch home `/tmp/hac4h`, linked `portrait.json` and `landscape.json` into the `herdr-portrait-layout` clone at bfe8ba7, plus `folder-bar`, `pane-header` and `tabs-bottom`; no right links; `herdr-app check` passed on every link.
- Check `landscape-sandbox`: in a sandbox window, `layout.switch --name landscape` and `--name portrait` each showed the layout in `herdr-app status` with no errors. The exact `keys.json` strings `layout.switch:landscape` and `layout.switch:portrait` ran through `herdr-app do` and switched the layout with no errors.

## Review

- Round 1 (Claude reviewer, Opus): no bugs, two nits, both fixed: the retired-name `rg` check now searches hidden folders; the layout invariant test reads the object form of `layout.switch` too.
- Round 2: no findings.
- Plan critique (fresh Claude, Opus): 10 findings, all fixed before acceptance.

## Limitations

- `f13 l` was not pressed in a window: herdr-app has no documented way to press a window key binding.
- Until the merge, the stowed `keys.json` and `settings.json` from main have no `landscape` look and no `f13 l`.
- On this Mac the old `right` links and clone go only after Etienne confirms no window shows `right`. On SteamOS Etienne trashes them with the command in `herdr-app-cores.md`.
- Archiving `eirvandelden/herdr-right-sidebar-layout` is a follow-up, by hand.
