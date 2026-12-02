# herdr-app core: the one default core, and the migration from the herdr TUI

herdr-app shows one herdr-core session per window: the `default` core, this computer. herdr-app groups spaces by machine. A core that `hc machine add` registered with the default core is another machine, and each machine folds as one group.

## The layout

The package holds a clone of the `main` layout, `right`, which puts the sidebar on the right and uses the `space-folders` list (see "Third-party mods") and the `tabs-right` clone. The window shows it after `herdr-app do layout.switch --name right`. Run that once per machine. Herdr rewrites `jsconfig.json` and the `.d.ts` files in a mod folder on every start, so `.gitignore` leaves them out.

## Change spaces

Etienne makes each app space by hand and starts claude in it. An app space is the space whose first terminal was spawned in the app's main checkout; the coordinator runs there.

Each change gets a change space: the space whose first terminal was spawned in the change's worktree. herdr-app nests it under the app space. The plan hand-off makes it, named after the slug, with the plan agent as its first terminal. The implement and review stages, and gh-dash, split into it, right of the last live pane of the change's row. `herdr-app-pane` finds the space by the spawn folder of its first terminal, never by name. `worktree-create` makes a change space with a login shell, and nothing when one exists. `--no-pane` makes the same space and never a pane beside the caller; when herdr-app makes no space, it warns and opens nothing. `--no-space` makes nothing: the plan hand-off passes it, because it makes the space itself.

The worktree sweep closes the change space before it removes the worktree, and waits up to 10 s for its terminals. When the space does not close (refused, terminals still live, or it holds the caller), the sweep keeps that worktree and says why. `HERDR_APP_SPACE_TIMEOUT` (10 s) and `HERDR_APP_SPACE_CLOSE_TIMEOUT` (10 s) set the waits.

When herdr-app refuses `space.new`, or the new space is not listed in time, `herdr-app-pane` warns and opens the pane beside the coordinator, as before. A space that shows up late holds a duplicate agent: close it by hand. A review on a branch without a change folder opens beside the coordinator too. Never use herdr's "New worktree" action: it runs its own `git worktree add`, which `worktree-create` and the worktree-first hook forbid.

## Third-party mods

`HERDR_APP_MODS` in `packages.conf` lists mods as `<name>=<owner>/<repo>:<path in repo>`. Task `install/tasks/55_install_herdr_app_mods.sh` clones each repository into `~/.local/share/herdr-app-mods/<owner>/<repo>` or fast-forwards it, links the mod folder as `~/.config/herdr-app/mods/<name>` and runs `herdr-app check` on the link. The first entry is `space-folders` from jankeesvw/herdr-space-folders. The task refuses to replace a path at the link that is not a link into that folder.

herdr-app does not reload a symlinked mod folder. After an update, restart herdr-app from a plain terminal. If the layout breaks, `ctrl-shift-l` switches back to another layout.

## Folders

The package neither stows nor seeds `~/.config/herdr-space-folders.json`; the mod writes it. On a new machine, create four folders in herdr-app by hand: `work`, `personal-apps`, `homelab` and `D&D`. A folder holds app spaces, not changes. `; ]`, `; [`, `cmd-alt-]`, `cmd-alt-[`, `ctrl-alt-cmd-]` and `ctrl-alt-cmd-[` step through the list as drawn, folders included (the `layout:right` section of `keys.json`).

## Retire the work core

The `work` core and its machine are retired. The move command recreates the spaces of a machine on this computer. It is temporary: a later change removes it. Etienne runs these steps from a plain terminal, never from an agent shell:

1. Pull `main` in the main checkout. Restow the `herdr-app` package with `-t "$HOME"`. Find dangling links under `~/.config/herdr-app` and `~/.local/share/herdr-app-migrate` and trash them.
2. `herdr-app do layout.switch --name right`.
3. Save `herdr-app-migrate stale --machine ''`. Run `herdr-app-migrate move --machine work`. Read the printed lines: one per terminal, `<space>`, `<tab>`, the listed terminal, the new pane, and `claude-code <id> resumed`, `codex <id> resumed` or `shell`. A skipped space prints `skipped` and its name.
4. Give every original work agent a verified replacement before step 5. Check each resumed agent against its work pane. A space printed as `skipped`, or a work agent whose pane got a shell (no record), moves by hand: create the space, or run `claude --resume <id>` or `codex resume <id>` in its pane. Then quit each work agent. Until then one session runs in two processes. Type in neither copy.
5. `herdr-app-migrate stale --machine work`, then `herdr-app-migrate close --machine work <ids>`.
6. `HC_SESSION=default hc machine rm work`.
7. `HC_SESSION=work hc server stop`.
8. Trash `~/.local/state/herdr-app/agents/work` and `~/.config/herdr-app/layouts/.state/cores.json`.

The move reads `herdr-app ls` and the agent records of core `work`. A pane that shows `claude-code` or `codex` and has a record under its terminal resumes that session, with its permission flags. Every other pane gets a login shell in its space folder. Moved panes split to the right in listed order; ratios and shapes are not kept. The move creates spaces only. It never closes or changes a work space. It refuses the whole move, before it creates a space, when a work space has an empty tab. To undo a wrong run, close only the ids that are new in a second `stale --machine ''` listing, or the id an "incomplete" refusal names, with `close --machine ''`, then run the move again. A half-built space is skipped on a rerun until it is closed.

## Stale spaces

`herdr-app-migrate stale --machine ''` lists the live spaces of this computer. `recent` entries are not listed. Etienne approves the list. Then `herdr-app-migrate close --machine '' <id>…` closes only those ids, or nothing. Close them before the first `build`, or `build` skips their names.

## Migration from the TUI

1. `herdr-app-migrate build --tui <session> --machine '' --dry-run` previews every space, tab, split and start command, and sends nothing. A registered machine takes its own `--machine` name and TUI session.
2. Run it again without `--dry-run`. It reads the whole TUI session and checks every layout first, so a refused layout creates nothing. It skips a workspace whose name is already a space on that machine, so a second run creates nothing. It prints one line per TUI pane: space, tab, TUI pane, herdr-app pane, and `claude <id> started`, `codex <id> started` or `shell`.
3. A failure after a space exists names that space and its id. Approve closing it, close it, and run again.
4. Etienne checks each resumed agent against its TUI pane, then quits each TUI agent himself. Until then one session runs in two processes. Type in neither copy.

Ratios of splits are not kept, and running programs and scrollback do not move.

## After a core restart

A core restart ends every agent. Every kept terminal gets a shell in its last folder. After the core runs, run `herdr-app-agents restore` from a plain terminal. It resumes each session that ran at shutdown in its own pane, with the same id, and prints how many it restored.

A `SessionStart` hook in Claude and Codex (`herdr-app-agents record`) writes one record per pane under `~/.local/state/herdr-app/agents/<core>/<terminal>.json`. Restore picks the records whose transcript changed in the 10 minutes before shutdown, and types only into a bare shell. A skipped pane gets one stderr line. For a pane with no record, run `claude --resume` or `codex resume` there and pick the session, or use the id from the pairing list.

## Starting and stopping cores

Start, restart or stop a core only from a plain terminal, never from an agent shell or a `!` command. The core holder copies the environment of the shell that starts it, so its `CLAUDE_*` variables then reach every terminal the core runs.

## The leader and the agent lists

`keys.json` adds a `;` leader sequence for most herdr-app shortcuts, such as `; t` for a new tab and `; space` for the `picker` mod. The `cmd-…` and `ctrl-…` bindings stay. Quit, hide, `layout.switch`, the window zoom (`app.zoom_in`, `app.zoom_out`, `app.zoom_reset`), copy and paste have no leader sequence; pane zoom is `; z`. On Linux, which has no `cmd`, use `ctrl-shift-c` and `ctrl-shift-v` to copy and paste in a terminal, `ctrl-shift-k` for the `picker` mod, `ctrl-shift-l` for `layout.switch`, and `ctrl-=`, `ctrl--` and `ctrl-0` to zoom. These `ctrl-…` keys are global on macOS too, so `ctrl--`, `ctrl-=`, `ctrl-+` and `ctrl-0` no longer reach terminal programs. `ctrl--` sends `^_`, which is undo in zsh and readline. In a terminal, `; ;` types a `;`, and `; space` opens the `picker` mod as it does elsewhere. To type `; `, type `; ;` and then a space. A `; ` typed in a shell or an agent prompt, as in `cd a; ls`, opens the `picker` mod. The leader also fires in a terminal: a `;` followed by a bound key runs that binding, so `ls;pwd` runs `tab.prev` at `; p`. A typed `;;`, as in a shell `case` arm or `for(;;)`, arrives as one `;`. Type `; ; ; ;` to get `;;`. In a herdr-app text input, such as a tab name, a `;` followed by a bound key fires that binding, and `; ;` types nothing. `; d` lists the done agents and `; b` the blocked ones, from the `agents-done` and `agents-blocked` mods. Both load one `main.js`, and each `mod.json` names its status. After a change to `keys.json`, check that `$HERDR_APP_HOME/keys.error` does not exist and that `herdr-app status` names no keys error. One bad binding drops every binding in the window.

Hold `ctrl+alt+cmd` to repeat a move without the leader: an arrow focuses the pane in that direction, `shift` + arrow swaps it, `n` and `p` go to the next and previous tab, `]` and `[` to the next and previous space, and `a` and `shift-a` to the next and previous agent. On Linux these chords need Super, so `; ` + arrow stays the fallback there. Neovim's leader is space, because herdr-app's `;` leader also fires inside terminals. `;` belongs to herdr-app: Neovim maps `;` to `<Nop>` in normal mode, so its repeat of the last `f` or `t` is off. In Neovim, `;x` and `;w` still run herdr-app's `pane.close` and `;p` its `tab.prev`. The floating terminal's `<leader>tt` toggle works in normal mode only.
