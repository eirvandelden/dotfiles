# Delivery account: space-per-change-with-folders

## Behaviour delivered

- Each change's worktree opens as its own herdr-app space, named after the slug and nested under its app space. The plan, implement and review panes and gh-dash of the change open there, right of the row's last live pane.
- An interactive plan hand-off shows its change space and focuses the plan pane. Every other stage opens in the background; the shown space and the focused pane stay the same.
- `worktree-create` with a pane opens the change space with a login shell, or nothing when the space exists.
- The worktree sweep closes the change space (waiting up to 10 s for its terminals) before it removes the worktree, and keeps the worktree when the close fails. `close-at` never closes a space that holds the own or the coordinator terminal.
- When `space.new` is refused or the space does not appear in time, the row opens beside the coordinator with a one-line warning.
- `deliver` (`close-idle`) finds a row's idle panes in whatever space holds them.
- Third-party herdr-app mods install from `HERDR_APP_MODS` in `packages.conf`. Install task 55 clones or fast-forwards each into `~/.local/share/herdr-app-mods/<owner>/<repo>`, links `~/.config/herdr-app/mods/<name>`, runs `herdr-app check`, names the rollback when the check fails, and never replaces a foreign path.
- The `right` layout's spaces list is the upstream `space-folders` mod. `; ]`, `; [`, `cmd-alt-]`, `cmd-alt-[`, `ctrl-alt-cmd-]` and `ctrl-alt-cmd-[` step through it (`layout:right` in `keys.json`).
- Docs: herdr-app-cores.md (change spaces, mod install, the four folders to create by hand), herdr-app-look.md, the deliver skill, and the glossary terms Change space and App space, with Row updated.

## Evidence

- Tests: `bin/test`, 140 files, 0 failed (fresh at 450e2a18).
- Lint: rubocop on 14 changed Ruby files, no offenses; shellcheck `-x -S warning` on 6 changed shell files, clean; markdownlint no-hardwrap on 7 changed docs, clean.
- Install task, real run on this Mac: the first run cloned jankeesvw/herdr-space-folders and linked the mod; later runs fast-forwarded and kept the link; `herdr-app check` passed.
- Real app, branch `herdr-app-pane` on a scratch worktree: `open --worktree` made the space with a login shell, a second open made nothing; a haiku stage split into that background space; the shown space and focused pane never changed; `close-at` closed the space and its terminals.
- Real app, branch package stowed and herdr-app restarted by Etienne: the sidebar shows the space-folders list with `scratch-nesting-check` nested under Dotfiles (+work), opened in the background; `space-folders.next` and `.prev` step through the list as drawn.

## Review

- Round 1 (Claude reviewer): no bugs, no security findings; 5 nits fixed (sweep warning cause, rollback advice after a failed check, Proof test name, glossary word in a test, shared open helpers in panes.rb).
- Round 2 (Claude reviewer): no findings. No Codex review, as the plan records.

## Decisions taken during delivery

- Rebased onto the merged work-core retirement (PR #307): the plan now names layout `right` instead of `cores`; `spaces-cores` was already gone. The agreed behaviour is unchanged.
- Removing `herdr-app-migrate move` stays out of this change; herdr-app-cores.md no longer says this change removes it.

## Limitations

- `worktree-remove` does not close the change space, because it never removes a worktree; only the sweep does. `close-at` finds a space only while its worktree folder exists.
- No folders exist yet, so space-folders' folder rows were not seen in the real app. Etienne creates work, personal-apps, homelab and D&D by hand.
- The sweep's close was not run on a real merged branch; the `close-at` it calls was checked on a live worktree.
- The herdr-app package is stowed from this worktree. After merge, unstow it there with `--no-folding --ignore='gpui-kit\.d\.ts' --ignore='jsconfig\.json'`, then restow from the main checkout with `--no-folding`.
