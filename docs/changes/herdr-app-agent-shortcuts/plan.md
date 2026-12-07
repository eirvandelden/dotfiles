# Plan: herdr-app agent and worktree shortcuts

Author: Etienne van Delden de la Haije. Status: accepted (2026-12-07). Type: feature. Delivery: autonomous. Codex review: no.

## Problem

In herdr-app, Etienne can start a new worktree, a Claude chat or a Codex chat only with the mouse: the tab bar's + opens the new-menu, whose rows run `tab.new` with the agent's argv or open the shipped worktree dialog. No keyboard shortcut does any of the three. The `;` leader also has no way to group related shortcuts, so every new shortcut takes one more top-level letter.

## Proposed outcome

The `;` leader gets Neovim-style categories: the leader, a category letter, then a command letter. `; a` is the agent category: `; a c` starts a Claude chat in a new tab, `; a o` a Codex chat, `; a n` and `; a p` go to the next and previous agent. `; w` is the worktree category: `; w n` asks for a branch name, makes the worktree with `worktree-create`, and shows its change space with focus, as the mouse dialog does.

## Affected users and systems

- Etienne, on the Model 100 and the Jomaa, in herdr-app on macOS (and Linux, where the leader is the fallback for `cmd`).
- `herdr-app/.config/herdr-app/keys.json` (stowed to `~/.config/herdr-app/keys.json`).
- `herdr-app-pane` (`herdr-app/.local/bin/herdr-app-pane`, `herdr-app/.local/share/herdr-app-pane/panes.rb`), used by the agent pipeline's stage panes and by `worktree-pane`.
- `worktree-create` (`git/.config/git/worktree-tools/worktree-create`), used unchanged.
- Neovim, where `;w` ran herdr-app's `pane.close`.

## Constraints

- Personal repository; delivery is autonomous (playbook §7a). No new dependency, system tool, migration or deploy file is needed.
- keys.json must keep working on Linux, where `cmd` is Super (`test_every_action_is_reachable_without_cmd`).
- One bad binding drops every binding in the window: after the change, `$HERDR_APP_HOME/keys.error` must not exist and `herdr-app status` must name no keys error.
- GPUI multi-stroke sequences are documented (`"ctrl-k ctrl-s"`); three strokes are not yet used in keys.json, so they need a live check.
- A key cannot be both a binding and the start of a longer sequence, or GPUI waits for a timeout. So `; a` and `; w` lose their single bindings.
- Agents and scripts that call `worktree-create` must never take focus from Etienne: only the worktree prompt asks for focus.
- Keep the design simple: lean on existing commands; no new script file.

## In scope

- keys.json, `global` section: add `; a c`, `; a o`, `; a n`, `; a p`, `; w n`; remove `; a`, `; shift-a`, `; w`.
- `herdr-app-pane open --worktree --focus` and `--change-space --focus`: show the change space and focus it, for a new space and an existing one.
- Tests in `test/herdr_app_keys_test.rb`, `test/herdr_app_panes_test.rb`, `test/herdr_app_pane_cli_test.rb`.
- Docs: `agents/.agents/skills/dotfiles-maintenance/references/herdr-app-cores.md` (leader paragraph and the Neovim `;w` note).
- Glossary: the terms under Domain terms.
- Three follow-up issues in `eirvandelden/keyboardio-config`, each body a hand-off: (1) move the herdr-app leader from `;` to F18, with Karabiner-Elements making a Caps Lock tap send F18 and a hold stay Ctrl; (2) the Model 100: an F18 key on the pinky column and a redesign of the bracket keys there; (3) regroup the other `;` shortcuts into categories. Etienne approves each issue text before it is posted.

## Out of scope

- The leader move to F18, Karabiner-Elements, and any Model 100 or Jomaa keymap change (follow-up issues).
- Regrouping the other `;` shortcuts into categories (follow-up issue).
- A which-key style hint that lists the keys after `; a` or `; w`.
- `; w o` (open worktree) and `; w r` (remove worktree).
- The herdr TUI (`herdr/.config/herdr/config.toml`) and the shipped worktree dialog.
- Changes to `worktree-create` or `worktree-pane`.

## Acceptance criteria

- `; a c` opens a new tab in the shown space that runs a Claude chat, as the new-menu's Claude row does.
- `; a o` opens a new tab that runs a Codex chat.
- `; a n` goes to the next agent and `; a p` to the previous one; `ctrl-alt-cmd-a` and `ctrl-alt-cmd-shift-a` still do the same in one stroke.
- `; a` alone, `; shift-a` and `; w` alone no longer act; `; x` still closes a pane.
- `; w n` splits a prompt below the focused pane. Typing `12-agent-keys` and Enter makes `.worktrees/12-agent-keys` off `origin/main` in that pane's repository, shows its change space with focus on its shell, and the prompt pane closes.
- `; w n` with an empty name and Enter creates nothing and closes the prompt pane.
- `; w n` in a pane outside a git repository shows `worktree-create`'s error and `Press a key to close.`; one key press closes the prompt; no space is made.
- `; w n` with the name of a worktree that already has a change space reuses the worktree and shows that change space; no second space appears.
- An agent that runs `worktree-create 12-x` (no prompt) still makes the change space without taking focus.
- After stowing, herdr-app loads keys.json with no keys error.

## Flagged concerns

- Three-stroke sequences and a pending `; a` followed by an unbound key (`; a x`) are not documented for herdr-app. Chosen side: build on GPUI's documented multi-stroke support and check it live first (Order of work step 1); if herdr-app refuses three strokes, stop and ask Etienne for other keys.
- The prompt script lives in a JSON string, which shellcheck does not see. Chosen side: accept it for the smaller change (design A); stub tests run the exact argv from keys.json.

## Decisions

- Target is herdr-app (`herdr-app/.config/herdr-app/keys.json`), not the herdr TUI — Etienne chose it in the brainstorm.
- Three shortcuts: new worktree; a new tab that starts a Claude chat; the same for Codex — Etienne asked for these.
- The worktree shortcut goes through `worktree-create` — herdr-app has no worktree command a key can run, and `mod.open` cannot pass the worktree dialog its props.
- The worktree shortcut asks for the branch name in a split pane, like `; g` — no extra script file; the pane closes after success.
- Claude and Codex open in a new tab (`tab.new` with argv), like the new-menu's agent rows — matches the mouse path.
- Neovim-style categories: `; a c` = Claude, `; a o` = Codex — Etienne uses the same category-then-command setup in Neovim and wants more commands behind one sensible category.
- Agent next/previous move to `; a n` / `; a p` — everything agent-related sits in one category.
- The worktree category is `; w`, new worktree `; w n`; `; w` as `pane.close` goes because `; x` already does it — room for `; w o` and `; w r` later.
- After `; w n`, focus switches to the new change space — same as the mouse dialog.
- Design A: lift the focus guard in `herdr-app-pane` for worktree and change-space opens — the smallest Ruby change; no new flags on `worktree-create`.
- The `;` leader's bottom-row pinky stretch is a real problem on the Model 100 and the Jomaa; the fix is a Caps Lock tap sending F18 through Karabiner-Elements (hold stays Ctrl) and an F18 key on the Model 100's pinky column — no printable key lost; the Jomaa's firmware is fixed and its Ctrl is Caps Lock, remapped by macOS.
- The leader stays a single key tapped before the letters, not a modifier combo — "preferably no chord".
- The leader move, the Model 100 keymap, and regrouping the other `;` keys are follow-up issues in `eirvandelden/keyboardio-config`, each with a hand-off body — Etienne asked for this split.
- Delivery: autonomous; no Codex code review — Etienne chose both.

## Open questions

None.

## Design

### Domain terms

- **Leader** (glossary): the `;` key. Its definition gains: "a leader category takes a third key".
- **Leader category** (new): a leader key that binds nothing itself and starts three-stroke sequences: `; a` is the agent category, `; w` the worktree category.
- **Worktree prompt** (new): the pane that `; w n` splits below the focused pane. It reads a branch name, runs `worktree-create --no-space`, opens the change space with a focus request, shows any error until a key press, and closes. Avoid: dialog (the shipped mod's word), panel.
- **Focus request** (glossary, widened): `focus: true` on `Panes#open`, or `--focus` on `herdr-app-pane open`. A stage pane holds focus once its agent is up. A worktree or change-space open shows its change space and focuses its first pane; when the space already exists, it only shows it. Without it, `open` restores the previously focused pane.
- **Change space** (glossary): unchanged.

### Diagrams

Before:

```mermaid
sequenceDiagram
  participant W as worktree-create name
  participant P as worktree-pane open
  participant C as herdr-app-pane open --worktree
  participant Pa as Panes#open
  participant Wi as Window
  W ->> P: path
  P ->> C: exec
  C ->> Pa: placement worktree, focus false (focus refused for worktree)
  Pa ->> Wi: open_space (space.new focus false)
```

After (`; w n`):

```mermaid
sequenceDiagram
  participant E as Etienne
  participant H as herdr-app
  participant Pr as Worktree prompt
  participant W as worktree-create --no-space
  participant C as herdr-app-pane CLI
  participant Pa as Panes#open
  participant Wi as Window
  E ->> H: ; w n
  H ->> Pr: pane.split down, argv sh -c
  Pr ->> W: branch name
  W -->> Pr: path on stdout
  Pr ->> C: open path --worktree --focus
  C ->> Pa: placement worktree, focus true
  alt no change space yet
    Pa ->> Wi: open_space (space.new focus false)
    Pa ->> Wi: show(space), focus(first pane)
  else change space exists
    Pa ->> Wi: show(space)
  end
  Pr -->> H: exit 0, prompt pane closes
```

```mermaid
classDiagram
  class Panes {
    +FOCUSABLE
    +open(cwd, command, row, placement, focus) String?
  }
  class Window {
    +open_space(request, seconds) Hash?
    +show(space) void
    +focus(pane) void
  }
  Panes --> Window : space.new, space.select, pane.focus
```

### Signatures

`HerdrAppPane::Panes` (`herdr-app/.local/share/herdr-app-pane/panes.rb`): places and closes herdr-app panes.

```ruby
# Placements that take a focus request: the stages, and the shell spaces.
FOCUSABLE = %i[column new_row worktree change_space].freeze

# ... focus: true (FOCUSABLE only) shows the change space and moves focus to the new pane; a worktree or
# change_space open whose space exists only shows that space and answers nil. A refused focus warns.
#: (String cwd, ?command: Array[String], ?row: String?, ?placement: Symbol, ?focus: bool) -> String?
def open(cwd, command: [], row: nil, placement: :column, focus: false)
```

- The guard `focus && !STAGES.include?(placement)` becomes `focus && !FOCUSABLE.include?(placement)`, still an `ArgumentError` (`unlisted` keeps refusing focus).
- Private `open_in`: for a SHELL_SPACES placement with focus, call `@window.show(space)` (rescuing `Refusal` with a warning, as `show_and_focus` does), then answer nil. `open_made` already shows and focuses a new space.

`herdr-app-pane` CLI (`herdr-app/.local/bin/herdr-app-pane`):

```ruby
# Refuses --focus unless the placement is in HerdrAppPane::Panes::FOCUSABLE.
#: (Array[String] options) -> Hash[Symbol, untyped]
def open_options(options)
```

keys.json, `global` section: remove `"; a"`, `"; shift-a"`, `"; w"`; add:

```json
"; a c": { "command": "tab.new", "args": { "argv": [ "claude" ] } },
"; a o": { "command": "tab.new", "args": { "argv": [ "codex" ] } },
"; a n": "agent.next",
"; a p": "agent.prev",
"; w n": {
  "command": "pane.split",
  "args": {
    "direction": "down",
    "argv": [ "sh", "-c", "<worktree prompt script>" ]
  }
}
```

The worktree prompt script, in POSIX `sh`:

1. `printf 'Branch: '`; `read -r name`; an empty name or end of input goes to step 5 at once.
2. `path=$("$HOME/.config/git/worktree-tools/worktree-create" --no-space "$name")` (not on PATH; `hand-off-plan.sh` uses the same path).
3. On success, `herdr-app-pane open "$path" --worktree --focus`, then step 5.
4. On any failure, the error stays on screen; print `Press a key to close.`, read one key (`stty -icanon -echo` when stdin is a tty, then `dd bs=1 count=1`), then step 5.
5. `exec herdr-app-pane close`: closes the prompt's own pane (`$HC_TERMINAL_ID`) on every path. hc keeps a terminal whose command exited (`panes.rb`, `settle`), so the prompt never relies on its exit to close.

Not checked: the dotfiles repository has no Steep setup (no `Steepfile`, no runner, hook or CI step); signatures stay inline `#:` comments, and adding Steep is out of scope.

### Complexity

- `; a c`, `; a o`, `; a n`, `; a p`: one herdr-app command each.
- `; w n`: today's `worktree-create` cost (fetch, sweep, `git worktree add`, init) plus one `herdr-app-pane open`. A new change space adds two window calls to today's `--worktree` open: `space.select` and `pane.focus`; the `ls` polling in `open_space` is unchanged. An existing change space costs `hc get` plus `ls` (`space_at`), then one `space.select`.
- No database.

### Invariants

- No leader binding is the start of another binding in the same effective table (`global` merged with `terminal`, and `layout:right`). Enforced by keys.json content; test `test_no_key_is_both_a_binding_and_a_prefix`.
- `ctrl-alt-cmd-a` and `ctrl-alt-cmd-shift-a` do what `; a n` and `; a p` do. Test `test_the_chords_repeat_their_leader_twins`.
- An open without a focus request sends no `space.select` and gives back focus it took, so `worktree-create` without the prompt never takes focus. Enforced by `Panes#open`; tests `test_worktree_open_without_focus_keeps_focus_on_a_new_change_space` and `test_worktree_open_without_focus_sends_no_select_for_an_existing_change_space` (both new, placement `:worktree`).
- Focus is refused for `unlisted`. Enforced by `FOCUSABLE` in `Panes#open` and the CLI; tests `test_open_with_focus_refuses_an_unlisted_placement`, `test_focus_with_unlisted_is_a_usage_error`.
- The worktree prompt calls `herdr-app-pane open` only after `worktree-create` printed a path. Enforced by the `&&` chain; test `test_worktree_prompt_waits_for_a_key_after_an_error`.
- The worktree prompt closes its own pane on every path but Ctrl-C. Enforced by the final `exec herdr-app-pane close`; the three worktree prompt tests each assert the `close` call.

### Alternatives

- **A, lift the focus guard (chosen).** Smallest Ruby change; an existing change space is shown, not duplicated; `worktree-create` and `worktree-pane` stay unchanged.
- **B, deepen `worktree-create`** (`--ask` with a `Prompt` class, `--show`, `worktree-pane show`). Rejected: four flags and about 15 tests for one binding; interactive I/O inside a sweep-and-create script.
- **C, built-in `space.new` only** (no Ruby change). Rejected: a 400-character script with hand-built JSON, and a second change space whenever the worktree already exists, which `close-at` and the sweep would not find.

## Design decisions

- `FOCUSABLE` keeps a guard instead of deleting it, so `--unlisted --focus` stays a usage error; no caller needs it.
- An existing change space gets `space.select` only, no `pane.focus`: the person sees the space with whatever pane last had focus there.
- The prompt reads the branch name raw; `worktree-create` and git report invalid names. No name validation in the prompt.
- The worktree prompt splits `down`, like `cmd-shift-d`, so it does not squeeze a narrow column.

## Integration points

- GPUI keymap sequences in herdr-app (three strokes).
- `worktree-create --no-space` (prints only the path on stdout).
- `herdr-app-pane open --worktree --focus` → `Panes#open` → `Window#open_space`, `#show`, `#focus`.
- `herdr-app status` and `$HERDR_APP_HOME/keys.error` for the keys check.
- Neovim's `;` `<Nop>` note.

## Files that change

- `herdr-app/.config/herdr-app/keys.json` — the five new bindings; three removed.
- `herdr-app/.local/share/herdr-app-pane/panes.rb` — `FOCUSABLE`, the guard, `open_in`, the doc comment of `open`.
- `herdr-app/.local/bin/herdr-app-pane` — the `--focus` guard reads `FOCUSABLE`; USAGE note.
- `test/herdr_app_keys_test.rb` — map, twins, prefix rule, worktree prompt stubs.
- `test/herdr_app_panes_test.rb` — focus for worktree and change-space opens.
- `test/herdr_app_pane_cli_test.rb` — `--worktree --focus` accepted; `--unlisted --focus` refused.
- `agents/.agents/skills/dotfiles-maintenance/references/herdr-app-cores.md` — the leader paragraph gets the `; a` and `; w` categories; the Neovim note drops `;w`.
- `GLOSSARY.md` — Leader (amended), Leader category, Worktree prompt, Focus request (widened).

## Order of work

1. Live check before any code. Never edit `~/.config/herdr-app/keys.json`: it links to the main checkout. Start a herdr-app sandbox as `herdr-app-look.md` step 2 says, with both a short `HERDR_APP_HOME` (holding a scratch keys.json with three-stroke test bindings) and a scratch `HC_SESSION`, so it stays off the real core. Stop the window by its pid, never `app.quit`, and a scratch core only with `HC_SESSION=<name> hc server stop`. Confirm herdr-app accepts three-stroke sequences (no `keys.error`), see what `; a x` and `; w x` do in a terminal, and that a `pane.split` whose argv exits closes its pane. If three strokes fail, stop and ask Etienne.
2. Write the acceptance tests in `test/herdr_app_keys_test.rb` (LEADER_MAP, CHORD_TWINS, prefix rule, three worktree prompt tests); run, watch them fail.
3. Change keys.json until the keys tests pass.
4. Write the Panes and CLI tests for focus on worktree and change-space opens; watch them fail. Replace the existing tests that reject the new combinations, keeping rejection for `unlisted`: `test_open_with_focus_refuses_a_non_stage_placement` becomes `test_open_with_focus_refuses_an_unlisted_placement`; in the CLI, `test_focus_with_worktree_is_a_usage_error` becomes `test_focus_with_unlisted_is_a_usage_error` and `test_change_space_refuses_focus` becomes `test_change_space_open_with_focus_shows_the_change_space`. Add the two no-focus `:worktree` tests.
5. Add `FOCUSABLE`, change the guards and `open_in`; tests green.
6. Update `herdr-app-cores.md` and `GLOSSARY.md`.
7. Run `bin/test`, rubocop, shellcheck, `steep check` where the repository runs it.
8. Live check as Etienne would, in the same kind of sandbox (scratch `HERDR_APP_HOME` and `HC_SESSION`) with the worktree's keys.json and the worktree's `herdr-app-pane` on `PATH`, run from a disposable git repository with its own bare origin under the scratchpad, so the sweep in `worktree-create` never touches real worktrees or their change spaces: press each new key, check `keys.error` and `herdr-app status`, record evidence with `delivery-evidence`. Never stow from the worktree.
9. Draft the three keyboardio-config issues with the `writing-as-etienne` skill; post each only after Etienne approves its text.

## Risks

- Three-stroke keys might not work in herdr-app (step 1 catches it).
- Typed text such as `cd x;a…` or Neovim `;w` no longer fires a binding at the second key; GPUI either types the waiting keys or waits for a timeout. Docs record what the live check shows.
- `pane.split` starts in the spawn folder of the focused terminal, not its current folder; a pane that was started outside the repository gets the not-a-repository error.
- If herdr-app makes no change space, `--worktree` opens a login shell below the prompt; it stays after the prompt closes (existing behaviour).
- A refused focus only warns and the prompt exits 0, so the warning closes with the pane.
- Ctrl-C at the prompt kills `sh` before `close` runs; hc keeps the terminal, so the pane stays until `; x`.

## Proof

- `; a c` opens a Claude tab → `test/herdr_app_keys_test.rb` `test_the_leader_map_binds_every_row`; live: check evidence for `; a c`.
- `; a o` opens a Codex tab → `test/herdr_app_keys_test.rb` `test_the_leader_map_binds_every_row`; live: check evidence for `; a o`.
- `; a n` / `; a p` and their chord twins → `test/herdr_app_keys_test.rb` `test_the_chords_repeat_their_leader_twins`.
- `; a`, `; shift-a`, `; w` no longer act; `; x` closes → `test/herdr_app_keys_test.rb` `test_the_retired_leader_keys_stay_unbound`, `test_the_leader_map_binds_every_row`.
- `; w n` makes the worktree and shows its change space with focus → `test/herdr_app_keys_test.rb` `test_worktree_prompt_opens_the_change_space_with_focus`; `test/herdr_app_panes_test.rb` `test_shell_space_open_with_focus_shows_and_focuses_the_new_change_space`; `test/herdr_app_pane_cli_test.rb` `test_worktree_focus_reaches_open_and_the_change_space_holds_focus`; live check.
- Empty name creates nothing → `test/herdr_app_keys_test.rb` `test_worktree_prompt_exits_on_an_empty_name`.
- Outside a repository the error waits for a key → `test/herdr_app_keys_test.rb` `test_worktree_prompt_waits_for_a_key_after_an_error`.
- An existing change space is shown, not duplicated → `test/herdr_app_panes_test.rb` `test_shell_space_open_with_focus_shows_the_existing_change_space`.
- An agent's `worktree-create` never takes focus → `test/herdr_app_panes_test.rb` `test_worktree_open_without_focus_keeps_focus_on_a_new_change_space`, `test_worktree_open_without_focus_sends_no_select_for_an_existing_change_space`; `test/worktree_pane_herdr_app_test.rb` (unchanged, still passes).
- herdr-app loads keys.json → check: `test -e "$HERDR_APP_HOME/keys.error"` fails and `herdr-app status` names no keys error, in the live check.
- Invariant: no key is both a binding and a prefix, enforced by keys.json → `test/herdr_app_keys_test.rb` `test_no_key_is_both_a_binding_and_a_prefix`.
- Invariant: focus refused for `unlisted`, enforced by `FOCUSABLE` → `test/herdr_app_panes_test.rb` `test_open_with_focus_refuses_an_unlisted_placement`; `test/herdr_app_pane_cli_test.rb` `test_focus_with_unlisted_is_a_usage_error`.

Per changed file, the unit tests expected:
- `herdr-app/.local/share/herdr-app-pane/panes.rb`: `Panes#open shows and focuses a new worktree change space on request`, `shows an existing change space on request and answers nil`, `refuses focus for unlisted`, `sends no space.select without a focus request`.
- `herdr-app/.local/bin/herdr-app-pane`: `accepts --worktree --focus`, `accepts --change-space --focus`, `refuses --unlisted --focus`.
- Replaced, not added: `test_open_with_focus_refuses_a_non_stage_placement`, `test_focus_with_worktree_is_a_usage_error`, `test_change_space_refuses_focus` (they reject what this change allows).
- `herdr-app/.config/herdr-app/keys.json`: the keys tests above (configuration with an existing test file).

Test setup: the keys tests read the tracked keys.json; the worktree prompt tests run its exact argv with `HOME` pointing at a temporary folder holding a stub `worktree-create`, and a logging stub `herdr-app-pane` on `PATH` (logging both `open` and `close`), feeding stdin. Panes tests use the existing fake `Window`/command line. The CLI tests use the existing stub `hc`/`herdr-app`.

---
Domain skills applied: software-design, glossary, diagrams, ruby-style, object-oriented-design.

## Critique

### Round 1 (codex gpt-6.1-sol)

- Prompt exit does not establish pane closure; hc keeps finished terminals → fixed (the prompt ends every path with `exec herdr-app-pane close`; tests assert the call; Ctrl-C risk recorded)
- Steps 4–5 omit existing tests that reject worktree and change-space focus → fixed (Order of work step 4 and Proof name the three replaced tests; rejection kept for `unlisted`)
- The sandbox omits core isolation and a disposable repository → fixed (steps 1 and 8 set a scratch `HC_SESSION` with `HERDR_APP_HOME` and run `worktree-create` in a disposable repository)
- The no-focus proof tests `:new_row`, not `:worktree` → fixed (two new `:worktree` no-focus tests for a new and an existing change space)
- `steep check` has no configured checker → fixed (Signatures now say "Not checked" with the reason)
