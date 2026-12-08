# Review: herdr-app-agent-shortcuts

The repository has no `REVIEW.md` or `REVIEW.local.md`; the reviewer defaults apply (Bugs, Security, Compliance, Design).

## Round 1 — 2026-12-07T15:37:30Z — 20a220e9

Checks: `bin/test` on the keys, panes, pane CLI and worktree-pane tests passes (4 files, 0 failed); rubocop on the touched Ruby files reports no offenses. `delivery-evidence status` holds only `lint rubocop` and `tests full-suite`.

Compliance: every test that `plan.md`'s Proof names exists. The three replaced tests are replaced as Order of work step 4 says; rejection stays for `unlisted`. No other test is weakened, skipped or deleted. Acceptance criteria: `; a c`, `; a o` (map test); `; a n`/`; a p` and twins; retired keys and `; x`; `; w n` success, empty name, error wait (prompt tests with the exact argv); existing change space shown, not duplicated (panes test); agent `worktree-create` keeps focus (two no-focus `:worktree` tests). Missing: the live criteria, see the first finding.

Security: the prompt passes the branch name quoted as one argument; no secret, no new dependency. Nothing found.

- [ ] Important: No live check is recorded. Plan step 1 (three-stroke sequences load with no `keys.error`, what `; a x` and `; w x` do in a terminal) and step 8 (each new key pressed in a sandbox, `keys.error` absent, `herdr-app status` clean, focus lands on the new change space after the prompt pane closes) have no `delivery-evidence` entry. Three-stroke support is the plan's first flagged concern, and the acceptance criterion "After stowing, herdr-app loads keys.json with no keys error" has no other proof. Risks also says the docs record what a pending `; a` or `; w` does with an unbound third key (for example `ls;wc` in a shell); the leader paragraph does not say it yet — `herdr-app/.config/herdr-app/keys.json:80`, `agents/.agents/skills/dotfiles-maintenance/references/herdr-app-cores.md:54` → dismissed: Etienne chose to ship without live key presses, recorded as a delivery limitation; the sandbox load of three-stroke bindings is recorded as evidence (three-stroke-keys-load), and the leader docs now say what a typed category does (docs: say what a typed leader category does)
- [ ] Nit: `--worktree --focus` drops the focus request without a word when herdr-app makes no change space and the coordinator's space already shows a shell in that folder: `open_beside` answers nil before any focus, while the `open` doc comment says a focus request shows and focuses — `herdr-app/.local/share/herdr-app-pane/panes.rb:345` → fixed (herdr-app-pane: focus a worktree shell already beside the coordinator)
- [ ] Nit: `open_in` tests `SHELL_SPACES.include?(placement)` in two guard lines in a row; one guard (`return focus ? show_only(space) : nil if SHELL_SPACES.include?(placement)`, or a branch) reads as one decision — `herdr-app/.local/share/herdr-app-pane/panes.rb:353` → fixed (herdr-app-pane: one guard for shell spaces in open_in)

## Round 2 — 2026-12-07T16:19:48Z — e7a3ffe5

Checks: `bin/test` on the keys, panes, pane CLI and worktree-pane tests passes (4 files, 21 runs, 0 failed); rubocop on the five touched Ruby files reports no offenses; shellcheck (`-s sh`) on the worktree prompt script from keys.json is clean.

Bugs: the round 1 fixes hold. `open_beside` focuses a worktree shell that already sits beside the coordinator (`test_worktree_open_with_focus_focuses_the_shell_beside_the_coordinator_when_no_space_can_be_made`); `open_in` has one guard for shell spaces. A refused `space.select` in `show_only` warns and answers nil, as `show_and_focus` does. The prompt calls `herdr-app-pane` by name, as `; i` calls `herdr-app-issues`, so PATH is no new risk. Nothing found.

Security: the branch name stays one quoted argument; the prompt script is shellcheck-clean; no secret, no new dependency. Nothing found.

Compliance: every test in `plan.md`'s Proof exists, including `test_the_leader_map_binds_every_row` and `test_the_chords_repeat_their_leader_twins`. The three replaced tests are replaced as Order of work step 4 says; rejection stays for `unlisted`. No test is weakened, skipped or deleted. The live key presses stay a recorded delivery limitation (round 1). Nothing new found.

Design: `FOCUSABLE` and `open` match `### Signatures`; the new private methods (`show_only`, `shown_pane`, `focus_shown`) carry inline RBS signatures. No Law of Demeter chain, no query loop. No glossary Avoid word in a new name, comment or test (`teardown` is the Minitest hook). Nothing found.

No findings.
