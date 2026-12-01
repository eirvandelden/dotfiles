# Plan: One herdr-app space per change, in space folders

Author: Etienne van Delden de la Haije. Status: accepted (2026-12-01). Type: feature. Delivery: autonomous. Codex review: no.

Depends on: the work-core retirement change (its own plan and slug), merged first. The coordinator terminal t1cq sends this plan's pane a message when that pull request merges; only then does implement start.

Rebased 2026-12-01 onto the merged retirement (PR #307): layout `cores` is now `right` (`layouts/right.json`, stock `spaces` block), and `spaces-cores`, the personal label and the orange work mark are already gone. The references below follow that; the agreed behaviour is unchanged.

## Problem

In herdr-app every stage pane of a change (plan, implement, review, gh-dash) opens as a row inside the app's one space, beside the coordinator. A busy app space fills with the rows of several changes, and a change has no place of its own in the spaces list. The spaces list is one flat list: apps cannot be grouped by category (work, personal apps, homelab, D&D). The list is the stock `spaces` mod (the work-core retirement already replaced the `spaces-cores` clone). Third-party herdr-app mods have no install path: the only way today is to copy them into the package and track them by hand.

## Proposed outcome

Each change's worktree opens as its own space, named after the change slug and nested under its app's space. The plan, implement and review panes and gh-dash of that change live in that space. The space closes when the worktree is removed, as herdr's own worktree action does. The spaces list is the upstream `space-folders` mod (jankeesvw/herdr-space-folders), installed from its repository by an install task that also updates it, so Etienne can group app spaces in folders.

## Affected users and systems

- Etienne, working in herdr-app with a coordinator claude in each app space.
- `herdr-app-pane` (`herdr-app/.local/bin/herdr-app-pane` and `herdr-app/.local/share/herdr-app-pane/`), its callers `hand-off-plan.sh`, `start-review.sh`, `open-pr-dash.sh` (`herdr-app/.config/herdr-app/scripts/`), `git/.config/git/worktree-tools/worktree-pane`, and `deliver` (`close-idle`).
- The herdr-app package: `layouts/right.json`, `keys.json`.
- The installer: `packages.conf`, `install/utils.sh`, `install.sh`, a new install task.
- Docs: `agents/.agents/skills/dotfiles-maintenance/references/herdr-app-cores.md`, `herdr-app-look.md`, `GLOSSARY.md`.

## Constraints

- The work core is retired first (separate change). This plan assumes only the `default` core; `Machine` stays as it is.
- herdr-app 0.1.18: `space.new` takes `name`, `folder`, `argv`, `focus` and returns no space id. `space.close` takes `id` and `confirmed`. `space.select` takes `id`.
- Nesting (stock `spaces` logic, kept by `space-folders`): a space nests only when its first terminal is in a linked worktree and another space has its first terminal in that repo's main checkout. Verified 2026-11-30: a named space at `.worktrees/<slug>` nested under "Dotfiles (+work)".
- Never herdr's "New worktree" action: it runs its own `git worktree add`, which the worktree-first hook and `worktree-create` forbid. Worktrees still come from `worktree-create`.
- herdr-app does not reload a symlinked mod folder on change: an update needs a herdr-app restart, from a plain terminal.
- Edit sources in `~/Developer/dotfiles`, never the links in `~/`. No `stow` without instruction.
- Approved permissions: the space-folders dependency; the new install task, which runs `git clone`/`git pull` into `~/.local/share/herdr-app-mods/` and links `~/.config/herdr-app/mods/space-folders`; the implement stage may run that task once on this Mac to verify it.
- Ruby 4, inline RBS `#:` signatures, rubocop, shellcheck; `bin/test` runs the suite.

## In scope

1. A `HERDR_APP_MODS` list in `packages.conf`, entries `<name>=<owner>/<repo>:<path in repo>`, first entry `space-folders=jankeesvw/herdr-space-folders:mods/space-folders`.
2. An install task that, per entry, clones the repo into `~/.local/share/herdr-app-mods/<owner>/<repo>` or fast-forwards it, links `~/.config/herdr-app/mods/<name>` to the mod folder, runs `herdr-app check` on the link when herdr-app is installed, and says a herdr-app restart loads a changed mod.
3. The `right` layout's `spaces` block uses `space-folders` (the retirement already removed `mods/spaces-cores/` and renamed layout `cores` to `right`).
4. A `layout:right` section in `keys.json` that binds `cmd-alt-]`/`[`, `ctrl-alt-cmd-]`/`[` and `; ]`/`; [` to `space-folders.next`/`space-folders.prev`.
5. `herdr-app-pane open` puts stage panes in the change space: it makes the space with the stage agent as first terminal when none exists, else splits into it right of the row's last live pane.
6. An interactive plan hand-off shows the change space and focuses the plan pane once claude is up. Nothing else takes focus.
7. `herdr-app-pane open --worktree` (worktree-create without `--no-pane`) makes a change space with a login shell, or nothing when one exists.
8. `herdr-app-pane close-at` (the worktree sweep, through `worktree-pane close`) closes the change space and waits up to 10 s for its terminals; it exits 1 when the space does not close, and the sweep then keeps that worktree. `worktree-remove` only cleans up dev setup and closes nothing: unchanged.
9. `herdr-app-pane close-idle` (deliver) finds the row's panes in whatever space holds them.
10. Fallback: when `space.new` is refused or the space is not listed in time, warn and open the row beside the coordinator, as today.
11. Docs: herdr-app-cores.md describes change spaces, the mod install and the four folders (work, personal-apps, homelab, D&D) to create by hand; Row's definition follows the change space.

## Out of scope

- Retiring the work core (its own plan, merged first).
- `~/.config/herdr-space-folders.json`: the repo neither stows nor seeds it; Etienne creates the folders in herdr-app.
- Upstream's `main-folders` layout and its `alt-up`/`alt-down` keys.
- herdr TUI and Rex pane backends.
- `herdr-app-agents restore`: it types resume lines into existing bare-shell terminals and has nothing space-specific, so it needs no change.
- Moving rows that already exist in app spaces.
- Patching the upstream mod.

## Acceptance criteria

- Running the install task on a Mac without space-folders clones it and links `~/.config/herdr-app/mods/space-folders` to its `mods/space-folders`; running it again fast-forwards the clone and keeps the link.
- The right layout shows the space-folders list.
- `; ]` on the right layout shows the space below in the list as drawn, folders included.
- Handing off the plan of `fix-typo` from the Dotfiles app space opens a space named `fix-typo` whose first terminal is the plan agent in `.worktrees/fix-typo`; it shows nested under Dotfiles, comes in front, and the plan pane has focus.
- Starting implement for `fix-typo` opens its pane right of the row's last live pane in the `fix-typo` space; the Dotfiles space gets no pane, and focus stays where it was.
- After every pane of `fix-typo` closed, starting review makes the `fix-typo` space again with the reviewer as first terminal.
- Two repositories each with a change `fix-typo` get two spaces; a stage of one never lands in the other's space.
- When herdr-app refuses `space.new`, the implement pane opens beside the coordinator as today, with a one-line warning.
- `deliver` for `fix-typo` closes its idle stage panes in the `fix-typo` space; the plan pane, the delivering pane and gh-dash stay.
- `worktree-create spike` without `--no-pane` opens a `spike` space with a login shell and no pane in the app space; a second open for the same worktree opens nothing.
- When the worktree sweep removes the `fix-typo` worktree, it first closes the `fix-typo` space and its terminals; when the space does not close (refused, terminals still live after 10 s, or it holds the caller), the sweep keeps that worktree and says why.
- A review started on `main` (no change folder) opens right of the coordinator, as today.

## Flagged concerns

- `close-at` never closes a space that holds the own terminal or the coordinator. In autonomous delivery the coordinator is the plan pane inside the change space, so removing that worktree from that pane leaves the space open with a warning. Side chosen: never kill the caller.
- A space that `space.new` made but that is listed only after the timeout leaves an agent next to the fallback pane. Side chosen: fall back, as agreed ("a stage must always start"); the warning names the worktree so the late space can be closed by hand.

## Decisions

- Add the herdr-space-folders mod (jankeesvw/herdr-space-folders, MIT) to herdr-app — Etienne asked for it; the dependency is approved (brainstorm).
- Drop the `spaces-cores` clone, its personal label and orange work mark; the `cores` layout's spaces block uses `space-folders` — Etienne wants stock spaces back (brainstorm).
- Folders are categories, not apps: work, personal-apps, homelab, D&D — each holds app spaces (brainstorm).
- One space per change, nested under its app's space — leaves the row-per-change model (brainstorm).
- Scripts open the change space with `herdr-app do space.new --name <slug> --folder <worktree> --focus false`, never herdr's "New worktree" action — that action runs its own `git worktree add`, which the worktree hook forbids (brainstorm).
- Plan, implement and review panes of a change go inside that change's space (brainstorm).
- Type: feature — behaviour visibly changes.
- Retire the work core in its own plan, not this one — each change ships and is useful alone.
- Retire the work core first, then implement this plan — the work core shares this $HOME, so both cores would read and overwrite one `~/.config/herdr-space-folders.json`.
- Finish this plan now, implement after the retirement merges — the interview context is fresh now.
- Install third-party herdr-app mods from a `HERDR_APP_MODS` list in packages.conf with an install task that clones or pulls and links, like `HERDR_PLUGINS` — Etienne wants mods installed so they can be updated, not copied and tracked by hand.
- Leave `~/.config/herdr-space-folders.json` out of the plan: the repo neither stows nor seeds it; Etienne sets up the folders in herdr-app — the mod rewrites that file itself.
- Name the four folders (work, personal-apps, homelab, D&D) in herdr-app-cores.md — a new machine gets a written recipe.
- Etienne makes each app space by hand and starts claude there; a plan hand-off makes the change space — the coordinator lives in the app space.
- Start the stage agent as the change space's first terminal (`space.new` with argv) when no space for the worktree exists; otherwise split into that space — herdr's own worktree mod does this, and no idle shell pane is needed.
- Show the change space for an interactive plan; an --auto plan, implement and review never take focus — Etienne answers the plan pane next.
- Close the change space before the worktree sweep or worktree-remove removes the worktree, in place of today's close-at of shells — herdr's worktree mod closes the space (confirmed, waiting for its terminals) before `git worktree remove`.
- worktree-create without --no-pane opens a change space with a login shell as first terminal, unless a space for the worktree exists; never takes focus — same model as the pipeline.
- Rebind only the existing space keys (cmd-alt-]/[, ctrl-alt-cmd-]/[, ; ]/; [) to space-folders.next/prev in a `layout:right` section (the layout was `cores` when this was agreed) — no key changes for Etienne.
- When the change space cannot be made or found, warn and fall back to a row beside the coordinator in its space — a stage that does not start blocks the pipeline more than a pane in the wrong place.
- Delivery: autonomous. Codex review: no — one review, fewer tokens.
- Accept now; the coordinator waits for the work-core retirement PR to merge before it starts implement — one less step for Etienne.
- The coordinator (terminal t1cq) sends this pane a message when the work-core retirement PR merges; this pane then starts implement — Etienne: "ask the coordinator to send you a message".
- Approved: the new install task (git clone/pull into ~/.local/share/herdr-app-mods) and the link in ~/.config/herdr-app/mods; the implement stage may run the task once to verify — they are the change itself.
- Guard the switch to space-folders with `herdr-app check` and a sidebar screenshot after the restart — cheap, and covers the real app.
- Glossary: add Change space and App space, update Row — agreed terms outlive the change folder.
- Design: the least-change design — every CLI flag and script call stays; Window gains four methods; no locks, no new classes. Etienne: "agreed"; the change is only switching where panes open.

## Open questions

None.

## Design

### Domain terms

- **Change space** (new, agreed for the glossary): the one space on the own machine whose first terminal was spawned in a change's worktree; herdr-app nests it under the app space.
- **App space** (new, agreed): the space whose first terminal was spawned in an app's main checkout; the coordinator runs there.
- **Row** (changed): the stage panes of one change, side by side in its change space, or beside the coordinator in the fallback.
- Existing: Stage pane, Row record, Coordinator, Own space, Space, hc address, herdr-app address, Machine, Focus request.

### Diagrams

Before:

```mermaid
classDiagram
  class Panes { +open(cwd, command, row, placement, focus) +close(terminal) +close_idle(row) +close_at(cwd) }
  class Window { +space_of(terminal) +space_address(terminal) +new_tab(space, request) +shows?(address, cwd) +shell_at?(address, cwd) +await_agent(address, seconds) +focused() +split(anchor, direction, argv, folder) +focus(pane) +close(pane) }
  class Terminal { +real(path) +agent?() +at?(target) }
  Panes --> Window : asks
  Panes --> RowRecord : records stage panes
  Window --> Machine : finds own space
  Window --> Terminal : reads hc get
```

After (new methods only):

```mermaid
classDiagram
  class Panes { +open(cwd, command, row, placement, focus) +close(terminal) +close_idle(row) +close_at(cwd) }
  class Window { +space_at(folder) +open_space(request, seconds) +show(space) +close_space(space, seconds) +own_terminals() }
  class Terminal { +spawned_in?(folder) +live?() }
  Panes --> Window : asks
  Panes --> RowRecord : records stage panes
  Window --> Machine : filters own machine
  Window --> Terminal : reads hc get
```

Interactive plan hand-off, no change space yet:

```mermaid
sequenceDiagram
  participant H as hand-off-plan.sh
  participant P as Panes
  participant W as Window
  participant A as herdr-app
  H ->> P : open(worktree, row: slug, new_row, focus: true)
  P ->> W : space_at(worktree)
  W -->> P : nil
  P ->> W : open_space(name, folder, argv)
  W ->> A : do space.new focus false
  loop until a new space is listed or timeout
    W ->> A : ls, hc get first terminals of new ids
  end
  W -->> P : change space
  P ->> P : settle (RowRecord#append, await_agent)
  P ->> W : show(space), focus(plan pane)
```

### Signatures

`Terminal` — one `hc get` answer.

```ruby
# True when hc's top-level cwd (the spawn folder, not foreground.cwd) is folder, a real path.
#: (String folder) -> bool
def spawned_in?(folder)

#: -> bool
def live?
```

`Window` — the only pipeline code that sends `herdr-app ls` and `herdr-app do`. New public methods:

```ruby
# The space on the own machine whose first listed terminal was spawned in folder's real path, as
# {"id", "terminals" => rows like space_of}; nil when none.
#: (String folder) -> Hash[String, untyped]?
def space_at(folder)

# Sends space.new with focus false, then polls ls for a space id not listed before whose first terminal was
# spawned in request["folder"]; answers it, or nil when space.new is refused or nothing appears in seconds.
#: (Hash[String, untyped] request, Float seconds) -> Hash[String, untyped]?
def open_space(request, seconds)

# Sends space.select.
#: (Hash[String, untyped] space) -> void
def show(space)

# Sends space.close confirmed, then waits until none of its terminals is live; false after seconds.
#: (Hash[String, untyped] space, Float seconds) -> bool
def close_space(space, seconds)

# Every listed terminal in every space of the own machine, as space_of rows ("terminal" an hc address). One ls.
#: -> Array[Hash[String, untyped]]
def own_terminals
```

`Panes` — public signatures unchanged; behaviour:

- `open(cwd, command:, row:, placement:, focus:)`: without a row and not `:worktree`, today's path beside the coordinator, unchanged (a review on `main`). With a row, or `:worktree`: `space_at(cwd)` first. Found: `:worktree` answers nil; every other placement splits into that space, anchored right of the row's last live pane, else right of the space's first pane. None: `open_space(name: row (none for :worktree), folder: cwd, argv: rooted(cwd, command))`; its first terminal is the opened pane and `settle` runs on it as today. `focus: true` adds `show(space)` before `focus_pane`. `open_space` nil: warn, then today's path beside the coordinator.
- `close_idle(row)`: looks the recorded terminals up in `Window#own_terminals` (one `ls`), not only the coordinator's space.
- `close_at(cwd)`: `space_at(cwd)` found: when it holds the own or the coordinator terminal, or `close_space(space, 10.0)` answers false, raise Refusal (CLI exit 1, one line); else answer its terminal count. No space: today's per-pane shell close.
- `close(terminal)`: unchanged; it already finds any space through the `herdr.space` label.

CLI: flags and output unchanged; only the header comment changes. Scripts: unchanged calls; `start-review.sh` passes `git rev-parse --show-toplevel` instead of `pwd -P`, so a review from a subfolder finds the change space.

Install task (bash, `install/utils.sh`):

```bash
# Usage: install_herdr_app_mods "${HERDR_APP_MODS[@]}"   (items are <name>=<owner>/<repo>:<path>)
# HERDR_APP_MODS_GIT_BASE (default https://github.com) and HERDR_APP_MODS_DIR (default ~/.local/share/herdr-app-mods)
# let tests use a local repository.
install_herdr_app_mods()
```

Not checked: the dotfiles repository has no Steepfile.

### Complexity

S is the number of spaces on the own machine, P the polls before the new space is listed, T the terminals of a change space.

- `space_at`: 1 `ls` plus at most S `hc get` (first terminal per space; stops at the first match).
- `open` into an existing change space: `space_at` plus today's split and agent wait.
- `open` into a new change space: `space_at`, 1 `space.new`, P × (1 `ls` + 1 `hc get` per new id, normally one), then the agent wait. A focus request adds `space.select` and `pane.focus`.
- `close_at`: `space_at`, 1 `space.close`, at most (10 s / poll) × T `hc get`.
- `close_idle`: 1 `ls` plus 1 `pane.close` per idle pane.
- Install task: 1 `git clone` or `git pull --ff-only` per mod.

### Invariants

- A change space is found by its first terminal's spawn folder on the own machine, never by name — `Window#space_at`.
- `open_space` counts only a space id that was not listed before its `space.new` — `Window#open_space`.
- `Panes#open` sends `space.new` only when `space_at` answers nil — `Panes#open`.
- Only an interactive plan's open selects a space — the `focus` guard in `Panes#open` and the CLI's option check.
- `close_at` never closes a space that holds the own or the coordinator terminal — guard in `Panes#close_at`.
- Every stage pane is in the row record before its agent wait, whatever space holds it — `Panes#settle`.
- The install task never replaces a path at `~/.config/herdr-app/mods/<name>` that is not a link into `HERDR_APP_MODS_DIR` — guard in `install_herdr_app_mods`.

### Alternatives

- Fewest public methods: drops `--new-row` and `--worktree`, an empty command means a worktree shell. Rejected: flags change meaning by implication and more callers and tests change.
- Most robust lifecycle: `ChangeSpace` and `Worktree` objects, a flock per worktree and a focus lock. Rejected: two stages of one change never start at once in this pipeline, so the locks cost more than they save.
- Chosen: least change, with identity by spawn folder and new ids only.

## Design decisions

- `space_at` compares the spawn folder (hc top-level `cwd`), not `foreground.cwd`, so a shell that changed folder still identifies its space.
- `start-review.sh` passes the git toplevel, because `space_at` matches the exact worktree path.
- The decision names worktree-remove, but `worktree-remove` only cleans dev setup and never runs `git worktree remove`; the sweep is the one path that removes a worktree, so it is the one that closes the space.
- Install paths are overridable by environment variables so the task test runs against a local bare repository.
- Window gets a fifth public method, `own_terminals`, beyond the four in the agreed design: `close_idle` must see recorded terminals in any space, and only Window may send `herdr-app ls`. It does not change agreed behaviour.
- The change-space path applies only with a row or `--worktree`; without a row `open` keeps today's placement, so a review on `main` still opens right of the coordinator.
- `close-at` exits 1 when the change space does not close, and the sweep keeps that worktree (it checks `worktree-pane close`'s exit status, which it ignores today). This follows herdr's own worktree action, which refuses `git worktree remove` while the space's terminals still run.
- The install task fails with `herdr-app check`'s error when the linked mod does not load; it skips the check with one line when herdr-app is not installed.
- Implementation, 2026-12-01: `Window#close_space` raises Refusal when `space.close` is refused, so the reason reaches the CLI line; it answers false only when the terminals outlive the wait.
- Implementation: a `--worktree` space takes the worktree folder's name, so `worktree-create spike` makes a space named `spike`.
- Implementation: the waits are `HERDR_APP_SPACE_TIMEOUT` (space.new listing, default 10 s) and `HERDR_APP_SPACE_CLOSE_TIMEOUT` (default 10 s); tests set short values.
- Implementation: in a change space every placement anchors right of the row's last live pane, else the space's first pane; only the direction differs (`new_row` splits down).
- Implementation: the test `close_idle closes nothing when the own space is ambiguous` is gone. `close_idle` now reads `own_terminals`, which needs no own-space label, so the case cannot arise.

## Integration points

- herdr-app commands `ls`, `status`, `space.new`, `space.select`, `space.close`, `terminal.open`, `pane.focus`, `pane.close`; `hc get`.
- `worktree-create`/`worktree-pane`/`worktree-remove`/sweep (`git/.config/git/worktree-tools/`).
- `deliver` (`close-idle`), `open-pr-dash.sh` (`--unlisted`).
- GitHub: `jankeesvw/herdr-space-folders` (clone and pull).

## Files that change

- `herdr-app/.local/share/herdr-app-pane/panes.rb` — Terminal and Window methods above; Panes#open, #close_idle, #close_at.
- `herdr-app/.local/bin/herdr-app-pane` — header comment only.
- `herdr-app/.config/herdr-app/scripts/hand-off-plan.sh`, `start-review.sh`, `open-pr-dash.sh` — comments, position text; start-review uses the toplevel.
- `git/.config/git/worktree-tools/worktree-pane`, `git/.config/git/worktree-tools/README.md` — comment and doc text for the change space; worktree-pane passes close-at's exit status on.
- `git/.config/git/worktree-tools/lib/sweep.rb` — `remove_worktree` keeps the worktree, with a warning, when `close_pane` fails.
- `test/worktree_sweep_test.rb` — the sweep keeps a worktree whose space did not close.
- `herdr-app/.config/herdr-app/layouts/right.json` — spaces block mod `space-folders`.
- `herdr-app/.config/herdr-app/keys.json` — `layout:right` section.
- `packages.conf` — `HERDR_APP_MODS`.
- `install/utils.sh` — `install_herdr_app_mods`.
- `install/tasks/55_install_herdr_app_mods.sh` (new) and `install.sh` — run it after stow.
- `test/herdr_app_harness.rb` — fake World learns `space.new`, `space.select`, `space.close`.
- `test/herdr_app_panes_test.rb`, `test/herdr_app_window_test.rb`, `test/herdr_app_worker_scripts_test.rb`, `test/worktree_pane_herdr_app_test.rb`, `test/herdr_app_pane_cli_test.rb`, `test/herdr_app_package_test.rb`, `test/herdr_app_look_test.rb`, `test/herdr_app_keys_test.rb` — new and adjusted tests.
- `test/herdr_app_mods_install_test.rb` (new).
- `agents/.agents/skills/dotfiles-maintenance/references/herdr-app-cores.md`, `herdr-app-look.md`, `agents/.agents/skills/deliver/SKILL.md` (one sentence), `GLOSSARY.md` — docs.

## Order of work

1. Write the acceptance test "a plan hand-off opens a change space with the plan agent as first terminal" in `test/herdr_app_worker_scripts_test.rb`, run it, watch it fail.
2. Teach the fake World `space.new`, `space.select`, `space.close`.
3. `Terminal#spawned_in?`, `#live?`; `Window#space_at`, `#open_space`, `#show`, `#close_space`, with unit tests.
4. `Panes#open` into a found or new change space, focus, fallback; then `close_idle`, `close_at`.
5. Scripts and worktree-pane comments; start-review toplevel.
6. `install_herdr_app_mods`, the task, `HERDR_APP_MODS`, `install.sh`, with its test.
7. Switch `right.json` to `space-folders`, add `layout:right` keys; adjust package, look and keys tests.
8. Docs and glossary.
9. Full suite, linters; run the install task once; restart herdr-app from a plain terminal (Etienne); exercise a hand-off in the real app.

## Risks

- `space.new` returns no id: identity by new id plus spawn folder; a late space leaves a duplicate agent (flagged).
- The right layout was cloned from `main` 0.1.15, space-folders from `spaces` 0.1.10: an older spaces clone may miss newer stock behaviour. Check `herdr-app check` and the sidebar after the switch.
- herdr-app writes `jsconfig.json` and `.d.ts` files into the linked mod folder, which is the clone; upstream's `.gitignore` ignores both, so `git pull --ff-only` stays clean.
- A stale link at `~/.config/herdr-app/mods/space-folders` pointing elsewhere: the task refuses instead of replacing it.
- Routing finds a change space by its first terminal's spawn folder; the sidebar nests by the first pane's live folder (stock `spaces` logic). If the first terminal changes folder, or the first pane closes and a pane elsewhere becomes first, the space may stop nesting while routing still finds it. Every stage pane starts in the worktree, so this needs a pane that moved away by hand. The real-app check covers nesting after the plan pane closes.
- Rejected: herdr's "New worktree" action, vendoring the mod, a seeded folders file, locks.

## Proof

- Install task clones and links, then fast-forwards and keeps the link → `test/herdr_app_mods_install_test.rb` `test_the_task_clones_and_links_a_missing_mod`, `test_a_second_run_fast_forwards_and_keeps_the_link`
- The right layout uses space-folders → `test/herdr_app_package_test.rb` `test_the_right_layout_uses_space_folders`
- `; ]` steps through the folder list → `test/herdr_app_keys_test.rb` `test_layout_right_binds_the_space_keys_to_space_folders`
- Plan hand-off opens a nested, shown change space with focus on the plan pane → `test/herdr_app_worker_scripts_test.rb` `test_plan_hand_off_opens_a_change_space_and_shows_it`
- Implement opens right of the row's last live pane in the change space, focus unchanged → `test/herdr_app_panes_test.rb` `test_a_stage_splits_into_the_change_space_right_of_the_row`
- A closed change space is made again by the next stage → `test/herdr_app_panes_test.rb` `test_a_stage_makes_the_change_space_again_when_it_is_gone`
- Two repositories with one slug get two spaces → `test/herdr_app_window_test.rb` `test_space_at_matches_the_spawn_folder_not_the_name`
- Refused `space.new` falls back beside the coordinator with a warning → `test/herdr_app_panes_test.rb` `test_a_refused_space_new_falls_back_to_the_row_beside_the_coordinator`
- deliver closes idle stage panes in the change space, keeps plan, own and gh-dash → `test/herdr_app_panes_test.rb` `test_close_idle_closes_idle_stage_panes_in_the_change_space`
- worktree-create opens a shell space once → `test/worktree_pane_herdr_app_test.rb` `test_worktree_create_opens_a_change_space_with_a_shell_in_the_new_worktree`, `test/herdr_app_panes_test.rb` `test_worktree_open_does_nothing_when_the_space_exists`
- The sweep closes the space before removal → `test/herdr_app_panes_test.rb` `test_close_at_closes_the_change_space_and_waits_for_its_terminals`
- The sweep keeps a worktree whose space did not close → `test/herdr_app_panes_test.rb` `test_close_at_refuses_when_the_terminals_outlive_the_timeout`, and `test/worktree_sweep_test.rb` `test_sweep_keeps_a_worktree_whose_pane_close_failed`
- A review on main opens right of the coordinator, with no space.new → `test/herdr_app_panes_test.rb` `test_open_without_a_row_splits_beside_the_coordinator_and_makes_no_space` (asserts anchor, direction and no `space.new`)
- A space.new that is accepted but not listed in time falls back with a warning naming the worktree → `test/herdr_app_panes_test.rb` `test_an_unlisted_change_space_falls_back_and_names_the_worktree`
- The install task fails when `herdr-app check` fails, and skips the check without herdr-app → `test/herdr_app_mods_install_test.rb` `test_a_failed_check_fails_the_task`, `test_the_task_skips_the_check_without_herdr_app`
- Invariant: a stage pane is in the row record before its agent wait, in a new change space too, enforced by `Panes#settle` → `test/herdr_app_panes_test.rb` `test_a_new_change_space_records_its_first_terminal_before_the_agent_wait`
- Invariant: only new ids count as the made space, enforced by `Window#open_space` → `test/herdr_app_window_test.rb` `test_open_space_ignores_a_space_listed_before_space_new`
- Invariant: close_at never closes the caller's space, enforced by `Panes#close_at` → `test/herdr_app_panes_test.rb` `test_close_at_keeps_a_space_that_holds_the_coordinator`
- Invariant: the task never replaces a foreign path, enforced by `install_herdr_app_mods` → `test/herdr_app_mods_install_test.rb` `test_the_task_refuses_a_foreign_path_at_the_link`
- Real app: the sidebar loads space-folders → check: `herdr-app check ~/.config/herdr-app/mods/space-folders`, then, after Etienne restarts herdr-app from a plain terminal, `herdr-app shot` of the sidebar recorded with `delivery-evidence record --kind check`; `ctrl-shift-l` switches the layout back if it breaks.
- Real app: a plan hand-off in herdr-app nests the change space under its app space, and it stays nested after the plan pane closes and implement opens → check: `delivery-evidence record --kind check` after a hand-off of a scratch slug, then `herdr-app ls` and a screenshot.
- Real app: `; ]` follows the drawn folder order, and a background stage opens while another space is in front without moving focus → check: with one folder holding two app spaces, press `; ]` and compare with the sidebar; start a scratch implement stage from another space; record both with `delivery-evidence record --kind check`.

Per changed file, the unit tests expected:
- `panes.rb` Terminal: `Terminal#spawned_in? compares the spawn folder`, `Terminal#live? reads state`.
- `panes.rb` Window: `#space_at finds the own machine's space by spawn folder`, `#space_at answers nil when none`, `#open_space answers the new space`, `#open_space answers nil on refusal`, `#open_space answers nil on timeout`, `#show sends space.select`, `#close_space waits for the terminals`, `#close_space answers false after the timeout`.
- `panes.rb` Panes: the Proof tests above.

Test setup: the existing fake World in `test/herdr_app_harness.rb` (stub `herdr-app` and `hc` on PATH), extended with the three space actions; a local bare git repository as the mod upstream through `HERDR_APP_MODS_GIT_BASE`; a stub `herdr-app` for `check`.

---
Domain skills applied: software-design, diagrams, glossary, dependencies (approved), dotfiles-maintenance.

## Critique

### Round 1 (codex gpt-6.1-sol)

- `worktree-remove` never calls `worktree-pane`, so it cannot close the space as the plan claimed → fixed (criterion and in-scope item name the sweep, the only path that removes a worktree; a design decision records why worktree-remove is unchanged)
- The sweep ignores the close status and removes the worktree anyway; `close_at` did not say what a failed close does → fixed (`close-at` exits 1 when the space does not close; the sweep keeps that worktree; `lib/sweep.rb` and `test/worktree_sweep_test.rb` added to files and proof)
- Every placement used `space_at`, so a review on `main` would land in the app space beside its first pane → fixed (the change-space path applies only with a row or `--worktree`; a new proof test asserts anchor, direction and no `space.new`)
- `close_idle` needs a listing across spaces that none of the four Window methods gives → fixed (fifth public method `Window#own_terminals`, recorded under Design decisions)
- Routing by spawn folder and sidebar nesting by live folder are different contracts → fixed (recorded as a risk; the real-app check now covers nesting after the plan pane closes)
- Proof missed timeout fallback, `herdr-app check` failure, no herdr-app, record-before-wait and real navigation order → fixed (named tests added for each; real-app checks for `; ]` order and a background stage while another space is in front)
