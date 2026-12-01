# Delivery account: retire-work-core

## Behaviour delivered

- `herdr-app-migrate move --machine work` rebuilds every space of machine `work` on this computer: same space name, folder and tab names; further panes of a tab split right in listed order. A shown Claude or Codex agent with an agent record of core `work` resumes its session with its recorded flags; every other pane gets a login shell in the space folder. A name that already exists is skipped (`skipped\t<name>`); a second run creates nothing; an empty tab refuses the whole move before any create; the move never closes a work space.
- The installer no longer starts or registers a `work` core: task 27, its `install.sh` line and its test are removed.
- Layout `cores` is now `right`, with the `tabs-right` clone and the stock `spaces` list; `core-look`, `spaces-cores` and the orange themes are removed.
- The `herdr-app-tabs` skill, the `dotfiles-maintenance` skill and references, a code comment and the glossary describe one `default` core. `references/herdr-app-cores.md` holds the hand steps to retire the live work core.

## Evidence

- Tests: `bin/test`, 139 files, 0 failed (fresh at 7c3f06bd).
- Lint: rubocop on the 8 changed Ruby files, no offenses; shellcheck `install.sh`, clean; markdownlint with the repository's no-hardwrap config on the 5 changed docs, clean.
- The grep for removed names (`spaces-cores`, `core-look`, `tabs-cores`, `layouts/cores.json`, orange themes, task 27) prints nothing outside `docs/changes/`.

## Review

- Round 1 (Claude reviewer): no bugs, no security findings; 2 nits fixed (skill reference line; plan signature and complexity matched to the code).
- Round 2 (Claude reviewer): no findings. No Codex review, as the plan records.

## Limitations

- No sandbox GUI check of the `right` layout or a real move run: Etienne chose to skip it, because the live herdr-app window was at risk. Etienne checks the layout and the move in hand steps 2 to 4 after merge.
- Split ratios and shapes are not kept, and a moved shell pane starts in its space folder.
