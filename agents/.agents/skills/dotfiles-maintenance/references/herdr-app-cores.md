# herdr-app core: the one default core

herdr-app shows one herdr-core session per window: the `default` core, this computer. herdr-app groups spaces by machine. A core that `hc machine add` registered with the default core is another machine, and each machine folds as one group.

## The layout

Two layouts come from `eirvandelden/herdr-portrait-layout` (see "Pinned mods and layouts"), with the `folder-bar`, `pane-header` and `tabs-bottom` mods: `landscape` for the laptop and `portrait` for a tall and narrow panes area at the desk. The window shows one after `herdr-app do layout.switch --name landscape` (laptop) or `--name portrait` (desk). Run that once per machine. `f13 l` toggles between them (the `layout:portrait` and `layout:landscape` sections of `keys.json`). In `portrait`, `f13 f`, `f13 g`, `f13 i` and every `herdr-app-pane` split open down (the `layout:portrait` section of `keys.json`, and `Panes::DOWNWARD_LAYOUTS`). Herdr rewrites `jsconfig.json` and the `.d.ts` files in a mod folder on every start; the repositories ignore them.

## Change spaces

Etienne makes each app space by hand and starts claude in it. An app space is the space whose first terminal was spawned in the app's main checkout; the coordinator runs there.

Each change gets a change space: the space whose first terminal was spawned in the change's worktree. herdr-app nests it under the app space. The plan hand-off makes it, named after the slug, with the plan agent as its first terminal. The implement and review stages, and gh-dash, split into it, after the last live pane of the change's row, in the layout's direction. `herdr-app-pane` finds the space by the spawn folder of its first terminal, never by name. `worktree-create` makes a change space with a login shell, and nothing when one exists. `--no-pane` makes the same space and never a pane beside the caller; when herdr-app makes no space, it warns and opens nothing. `--no-space` makes nothing: the plan hand-off passes it, because it makes the space itself.

The worktree sweep closes the change space before it removes the worktree, and waits up to 10 s for its terminals. When the space does not close (refused, terminals still live, or it holds the caller), the sweep keeps that worktree and says why. `HERDR_APP_SPACE_TIMEOUT` (10 s) and `HERDR_APP_SPACE_CLOSE_TIMEOUT` (10 s) set the waits.

When herdr-app refuses `space.new`, or the new space is not listed in time, `herdr-app-pane` warns and opens the pane beside the coordinator, as before. A space that shows up late holds a duplicate agent: close it by hand. A review on a branch without a change folder opens beside the coordinator too. Never use herdr's "New worktree" action: it runs its own `git worktree add`, which `worktree-create` and the worktree-first hook forbid.

## Pinned mods and layouts

`HERDR_APP_MODS` in `packages.conf` lists mods as `<name>=<owner>/<repo>[@X.Y.Z]:<path in repo>`. `HERDR_APP_LAYOUTS` lists layouts as `<name>=<owner>/<repo>[@X.Y.Z]`. Task `install/tasks/55_install_herdr_app_mods.sh` clones each repository into `~/.local/share/herdr-app-mods/<owner>/<repo>` or fast-forwards it. It links each mod folder as `~/.config/herdr-app/mods/<name>`, and a layout's `layouts/<name>.json` and every `mods/*` folder into `~/.config/herdr-app`. It runs `herdr-app check` on every mod link. The task refuses to replace a path at a link that is not a link into that folder.

An entry with `@X.Y.Z` is a Pin: the clone stays detached at that tag and is never pulled. Updating is editing the tag in `packages.conf`; going back is setting an older tag; dropping the pin returns the clone to its default branch. One repository has one pin across both arrays. Etienne's herdr repositories are pinned: herdr-space-finder and herdr-golden-ratio. `space-folders` is not his and stays unpinned. herdr-portrait-layout is unpinned too, until a release tag exists; every install run then pulls its main branch.

Old stow folders block the links. On a machine that had the stowed mods, move them away once with `trash` before the first install: `~/.config/herdr-app/mods/{golden-ratio,agents-done,agents-blocked}`. A machine that still has the retired `right` layout also trashes its old links and clone once: `~/.config/herdr-app/layouts/right.json`, `~/.config/herdr-app/mods/{tabs-right,pane-right}` and `~/.local/share/herdr-app-mods/eirvandelden/herdr-right-sidebar-layout`, after no window shows `right`.

herdr-app does not reload a symlinked mod folder. After an update, restart herdr-app from a plain terminal. If the layout breaks, `ctrl-shift-l` switches back to another layout.

## Folders

The package neither stows nor seeds `~/.config/herdr-space-folders.json`; the mod writes it. On a new machine, create four folders in herdr-app by hand: `work`, `personal-apps`, `homelab` and `D&D`. A folder holds app spaces, not changes. `f13 ]`, `f13 [`, `cmd-alt-]`, `cmd-alt-[`, `ctrl-alt-cmd-]` and `ctrl-alt-cmd-[` step spaces with the stock `space.next` and `space.prev` in every layout, in Herdr's own order, not the drawn folder order.

## After a core restart

A core restart ends every agent. Every kept terminal gets a shell in its last folder. After the core runs, run `herdr-app-agents restore` from a plain terminal. It resumes each session that ran at shutdown in its own pane, with the same id, and prints how many it restored.

A `SessionStart` hook in Claude and Codex (`herdr-app-agents record`) writes one record per pane under `~/.local/state/herdr-app/agents/<core>/<terminal>.json`. Restore types only into a bare shell. A skipped pane gets one stderr line. For a pane with no record, run `claude --resume` or `codex resume` there and pick the session.

Every `SessionStart`, `UserPromptSubmit` and `Stop` hook also runs `herdr-app-agents refresh`. A refresh asks the own core for its live agents (`hc ls --json`) and updates the live list, `<state>/herdr-app/agents/<core>/.live-list.json`: one streak per terminal. Restore resumes every terminal that was live at the last refresh before the core started, however long its agent sat idle. An agent that ended before that refresh stays a bare shell. A refresh also records its own caller when the caller's record is missing or names another session, and adopts a live Claude terminal that has no record, from its process file (`~/.claude/sessions/<pid>.json`). A live terminal on the list with no record gets the stderr line `no agent record`.

A core with no live list, or one whose newest refresh before the core started lies more than an hour before the last transcript write, falls back to the old rule: records whose transcript changed in the 10 minutes before shutdown. Restore warns once for that core.

## Starting and stopping cores

Start, restart or stop a core only from a plain terminal, never from an agent shell or a `!` command. The core holder copies the environment of the shell that starts it, so its `CLAUDE_*` variables then reach every terminal the core runs.

## The leader

`keys.json` adds an F13 leader sequence for most herdr-app shortcuts, such as `f13 t` for a new tab and `f13 space` for the `space-finder` mod, from `eirvandelden/herdr-space-finder`. Write a space after `f13`: herdr-app refuses `f13-space`, because F13 is not a modifier. `cmd-p` opens the shipped `picker` mod. The `cmd-…` and `ctrl-…` bindings stay. Quit, hide, `layout.switch`, the window zoom (`app.zoom_in`, `app.zoom_out`, `app.zoom_reset`), copy and paste have no leader sequence; pane zoom is `f13 z`. On Linux, which has no `cmd`, use `ctrl-shift-c` and `ctrl-shift-v` to copy and paste in a terminal, `ctrl-shift-k` for the `picker` mod (the shipped one, as `cmd-p`), `ctrl-shift-l` for `layout.switch`, and `ctrl-=`, `ctrl--` and `ctrl-0` to zoom. These `ctrl-…` keys are global on macOS too, so `ctrl--`, `ctrl-=`, `ctrl-+` and `ctrl-0` no longer reach terminal programs. `ctrl--` sends `^_`, which is undo in zsh and readline. In a terminal, `f13 space` opens the `space-finder` mod as it does elsewhere. F13 types nothing in a shell, so typed text such as `cd a; ls` never fires a binding. A leader category binds nothing itself and takes a third key: `f13 a` is the agent category (`f13 a c` starts a Claude chat in a new tab, `f13 a o` a Codex chat, `f13 a n` and `f13 a p` go to the next and previous agent) and `f13 w` the worktree category (`f13 w n` asks for a branch name, makes the worktree with `worktree-create`, and shows its change space with focus). `f13 a`, `f13 shift-a` and `f13 w` alone do nothing. What an unbound third key, as in `f13 a x`, does in a terminal was not checked live. After a change to `keys.json`, check that `$HERDR_APP_HOME/keys.error` does not exist and that `herdr-app status` names no keys error. One bad binding drops every binding in the window.

Hold `ctrl+alt+cmd` to repeat a move without the leader: an arrow focuses the pane in that direction, `shift` + arrow swaps it, `n` and `p` go to the next and previous tab, `]` and `[` to the next and previous space, and `a` and `shift-a` to the next and previous agent (the twins of `f13 a n` and `f13 a p`). On Linux these chords need Super, so `f13` + arrow stays the fallback there. On SteamOS, `install/tasks/52_configure_keyboard_remap.sh` makes Caps Lock send F13 on every keyboard except the Model 100, with a udev hwdb file and the xkb option `fkeys:basic_13-24`; log out and in after it runs. Neovim's leader is `;`. Zed keeps `;` as its own leader. The floating terminal's `<leader>tt` toggle works in normal mode only.
