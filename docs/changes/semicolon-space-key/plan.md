# Plan: F13 leader keys, home-row mods and a typing profile

Author: Etienne van Delden de la Haije. Status: accepted (2026-12-18). Type: feature. Delivery: autonomous. Codex review: no.

Update 2026-12-18 (first accepted 2026-12-10): the dotfiles review found that Linux loses every herdr-app leader shortcut. This update adds Caps Lock → F13 on Linux (SteamOS). Everything else stays as accepted.

Slug and branch: `semicolon-space-key` in both repositories (kept from the first request, so the worktree and tooling stay valid).

## Problem

Etienne starts every herdr-app and Zed shortcut with the `;` leader (`; space` opens Space finder, `; a n` the next agent). In Dvorak, `;` sits on the lower left, under the left pinky, so many leader combinations are physically uncomfortable, and the right pinky has no way to start a shortcut at all. On the Model 100 the home-row mods sit one row above the home row, on `' , . p` / `g c r l`, and Etienne wants them on the home row. Moving them there raises the risk of accidental mods, and today's timing values are generic, not tuned to how Etienne types.

herdr-app also runs on SteamOS, with the same `keys.json`. Once the leader is F13, no keyboard there types the leader: the Jomaa and other keyboards send no F13, and Linux xkb names the F13 key code `XF86Tools`, so even the Model 100's F13 may not reach herdr-app as `f13`.

## Proposed outcome

- On the Model 100 either pinky starts a shortcut from the home row: a held outer home-row key sends F13, and F13 is the herdr-app leader. Hold the left one and tap space to open Space finder. The Mac keyboards get F13 from Caps Lock, under the left pinky. Zed keeps `;` as its leader, and neovim moves its leader from Space to `;`, so both editors share one leader and Etienne relearns less.
- Tapping the Model 100 keys still types what they type today: `(` and `-`. On the Jomaa and the built-in keyboard, Caps Lock sends F13 and `-` stays a plain `-` (update 2026-12-11, see Decisions).
- The Model 100 home-row mods sit on the home row (`a o e u` / `h t n s`), and NUMBERS has its digits on the home row with the same mods.
- The tap-hold timing comes from a recording of Etienne's own typing, so fast typing gives letters and deliberate holds give mods.
- On SteamOS, Caps Lock sends F13 on every keyboard except the Model 100, and the F13 key reaches herdr-app as `f13` from every keyboard, the Model 100 included (update 2026-12-18).

## Affected users and systems

- Etienne, the only user of both repositories, on the Model 100 (QMK), the Jomaa Bluetooth keyboard and the MacBook built-in keyboard, with macOS software Dvorak.
- Etienne on SteamOS (Desktop mode, KDE Plasma), with the Jomaa, the Model 100 and any other keyboard plugged in.
- keyboardio-config: the QMK keymap, `tap_hold.c`/`.h`, `config.h`, `rules.mk`, the host tests in `test/tap_hold/`, the parity tool and the Chrysalis files, `docs/qmk-migration.md`, a new typing-profile tool.
- dotfiles: herdr-app `keys.json` and `test/herdr_app_keys_test.rb`, `GLOSSARY.md`, comments in `herdr-app/.config/herdr-app/scripts/hand-off-plan.sh` and `herdr-app/.local/share/herdr-app-pane/panes.rb`, the neovim config (`neovim/.config/nvim/lua/config/options.lua`, `keymaps.lua`), `packages.conf`, a new `keyboard-remap` stow package (a `hidutil` script and a LaunchAgent, macOS only), a udev hwdb file and a SteamOS-only install task, `install.sh`.

## Constraints

- macOS does Dvorak in software; keyboards send QWERTY positions. The keymap uses `DV_*` names. On the Mac keyboards the key that types `-` is QWERTY `'`.
- QMK mod-taps hold only modifiers, and an `LT()` tap key must be a basic keycode (`LT()` keeps its low byte). A hold that sends F13 uses the documented `LT(0, kc)` override in `process_record_user` (`docs/mod_tap.md:95-123` in the QMK checkout). `(` is shifted (`DV_LPRN` = `S(DV_9)`), so the override sends its tap.
- Chordal Hold, Permissive Hold per key and Flow Tap stay on. `tap_hold.c`'s same-hand roll rule (PR #14, the "claude" bug) stays and widens to every tap-hold key.
- herdr-app spike (2026-12-10, separate instance, live config untouched): `"f13-space"` is refused because F13 is not a modifier; `"f13 space"` and `"f13 a n"` fire, as taps and with F13 held. The dotfiles change is the `; ` → `f13 ` prefix swap.
- `hidutil` maps keys one to one and cannot tap-hold; Karabiner-Elements can. Karabiner must leave out the Model 100, whose firmware already tap-holds.
- The Nedap MDM profile `com.apple.system-extension-policy` (installed 2026-11-26, not removable) allows only three VPN network extensions. Karabiner's driver (`org.pqrs.Karabiner-DriverKit-VirtualHIDDevice`, team `G43BCU2T37`) never registers, and KMonad and kanata use the same driver.
- macOS Modifier Keys settings (`com.apple.keyboard.modifiermapping.<vendor>-<product>`) apply after `hidutil`; Caps Lock must be set to Caps Lock there for the `hidutil` mapping to show.
- The typing log is a keylogger: key positions rebuild the text. It exists only in a debug build that is never the default, only while Etienne types a prepared practice text, and the raw log is deleted after the analysis. Only summary statistics are committed.
- The `qmk` CLI on this Mac is broken today (`bad interpreter: /opt/homebrew/Cellar/qmk/1.1.8/libexec/bin/python`). `qmk compile`, `qmk flash`, `qmk console` and `bin/tap-hold-test` need it.
- One PR per repository: keyboardio-config first, then dotfiles.
- Linux xkb (xkeyboard-config `symbols/inet`) maps key code `<FK13>` (evdev `KEY_F13`) to the keysym `XF86Tools`, not `F13`. xkeyboard-config has the option `fkeys:basic_13-24` ("Use F13-F24 as usual function keys", listed in the xkeyboard-config 2.49 man page; the version that added it and its symbols were not confirmed, because the GitLab source refuses automated fetches). A system option works in Plasma Wayland and X11 sessions and shows in KDE's keyboard settings. KDE Plasma applies the options in `~/.config/kxkbrc`, group `[Layout]`: `Options` (comma-separated) and `ResetOldOptions=true`, which KDE's own dialog writes next to it.
- SteamOS keeps `/etc` across OS updates and wipes packages installed with pacman. A udev hwdb file in `/etc/udev/hwdb.d/` needs no new package and survives updates. Writing it needs sudo.
- udev hwdb merges every record that matches a device; for a key set twice, the later record wins (file name order, then order in the file). The Model 100 record must come after the catch-all records. The Model 100 is USB `3496:0006` (`keyboards/keyboardio/model100/keyboard.json` in the QMK checkout).
- `install.sh` runs a fixed `run_task` list (`install.sh:110-126`); a new task needs its own `run_task` line. `determine_os` (`install/utils.sh:48`) sets `OS` to `SteamOS`, `Debian`, `macOS` or `Unknown`; `OS_RELEASE_FILE` lets a test reach the SteamOS branch.
- Claude cannot reach the SteamOS machine from this Mac: no SSH host is set up. Every SteamOS check is Etienne's, after the merge.
- Permissions approved by Etienne for this delivery: `brew reinstall qmk` (rule 8); `karabiner-elements` in `packages.conf` (rule 11); `brew install --cask karabiner-elements` and `stow karabiner` on this Mac (rules 8, 12); a new `karabiner` stow package (rule 12); `gh issue create` on keyboardio-config with the approved parentheses text. Etienne flashes the keyboard (PROG key) and approves the Karabiner driver and input monitoring himself. Approved 2026-12-11 (plan mode): `brew uninstall --cask karabiner-elements`, `stow -D karabiner`, a new `keyboard-remap` stow package, `stow keyboard-remap` and loading its LaunchAgent. Approved 2026-12-18: on SteamOS, an install task that copies a hwdb file to `/etc/udev/hwdb.d/` with sudo, runs `systemd-hwdb update` and `udevadm trigger`, and adds `fkeys:basic_13-24` to the `Options` in `~/.config/kxkbrc` with `kwriteconfig6`.

## In scope

Phase 0 — before costly work (coordinator):

- Run `brew reinstall qmk`; check `qmk --version` and `qmk config -ro user.qmk_home`.
- Create the keyboardio-config issue "Find a better place for the parentheses" with the approved text (below, under Integration points).

Phase 1 — typing profile (keyboardio-config, PR 1):

- A keymap build option `TYPING_PROFILE` (off by default) that prints every raw key press and release with its matrix position and a 32-bit millisecond timestamp (`timer_read32()`, which does not wrap within a session) to the QMK console.
- `docs/typing-practice.md`: a practice text of English prose, Dutch prose, Ruby, Markdown and LaTeX snippets, with capitals and symbols.
- `bin/typing-profile`: reads a console log (lines may carry the `qmk console` device prefix), maps each matrix position to a hand and finger with a fixed table, and prints, per hand and finger, the gaps between key presses, how long nested keys overlap in rolls, and how long single taps stay down; then suggests `TAPPING_TERM`, `FLOW_TAP_TERM` and `SHIFT_FLOW_TAP_TERM`.
- A stop for Etienne's recording session; his confirmed values go into `config.h`, and the summary statistics (no raw log) into `docs/qmk-migration.md`.

Phase 2 — F13 keys and home-row mods (keyboardio-config, PR 1):

- Remove the parity tool and the Chrysalis files: `bin/keymap-parity`, `lib/keymap_parity.rb`, `lib/keymap_parity/`, `test/keymap_parity/`, `test/test_helper.rb` (the typing-profile tests do not use it), `Chrysalis_Keyboardio-Model-100_layout.json`, `Chrysalis_Keyboardio-Model-01_layout.json`, `Chrysalis.pdf`, and the parity text in `docs/qmk-migration.md`.
- Base r2c0 `LPRN_F13` (QMK matrix [2,7]): tap `(`, hold F13. Base r2c13 `MINS_F13` (QMK matrix [6,0]): tap `-`, hold F13. (`rNcM` names a Kaleidoscope position: row N, column M of 0–15.)
- Base mods move from row 1 to row 2 in the same order (pinky Ctrl, ring Alt, middle Cmd, index Shift); row 1 becomes plain `' , . p` / `g c r l`.
- NUMBERS: the ten main keys of rows 1 and 2 swap (digits with mods on row 2, `! @ # $ %` / `^ & * ( )` on row 1); outer and inner columns stay.
- `tap_hold.c`: F13 key handling, the widened roll rule, Flow Tap for the F13 keys and digits, a separate Shift Flow Tap window, and one-shot taps for the Shift mod-taps so a flow-tapped `u`/`h` that stays down cannot repeat (`ppp/`, `docs/qmk-migration.md` "Dual-use timing").
- Timing: `TAPPING_TERM` 250 ms, `FLOW_TAP_TERM` 150 ms, `SHIFT_FLOW_TAP_TERM` 100 ms as starting values, replaced by the values Etienne confirms in phase 1.
- Host tests; `docs/qmk-migration.md` for the F13 keys, home-row mods, timing and the opposite-hand F13 rule.
- A stop for the keyboard check before PR 1 opens.

Phase 3 — dotfiles (PR 2):

- A dotfiles worktree `semicolon-space-key` that commits a copy of the accepted plan in `docs/changes/semicolon-space-key/plan.md`.
- `keys.json`: every `; ` prefix becomes `f13 `; the `; ;` → `send:;` binding goes. `test/herdr_app_keys_test.rb` follows.
- `GLOSSARY.md`: **Leader** becomes the F13 key; **Leader category** and the terms that quote `; x` sequences follow. Every other place that quotes a `; x` sequence follows: the comments in `hand-off-plan.sh`, `panes.rb` and `test/herdr_app_keys_test.rb`, `agents/.agents/skills/dotfiles-maintenance/references/herdr-app-cores.md`, `agents/.agents/skills/plan/SKILL.md`.
- Neovim: the leader becomes `;` (`vim.g.mapleader` in `lua/config/options.lua`, which LazyVim loads before its plugins), and the `;` `<Nop>` reservation for herdr-app in `lua/config/keymaps.lua` goes.
- `keyboard-remap` stow package (update 2026-12-11, replaces Karabiner): `.local/bin/keyboard-remap` runs `hidutil` to map Caps Lock (`0x700000039`) to F13 (`0x700000068`) on the built-in keyboard (`Built-In`) and the Jomaa (`0x04E8`:`0x7021`) only, never globally; a LaunchAgent `family.vandelden.keyboard-remap` runs it at load and every 15 s, because a Bluetooth reconnect drops the mapping; `keyboard-remap` in `STOW`. The unused Karabiner package is kept on branch `karabiner-tap-hold`.
- Caps Lock → F13 on SteamOS (update 2026-12-18): `install/hwdb/70-keyboard-remap.hwdb`, which maps Caps Lock to `f13` on every USB and Bluetooth keyboard and the built-in AT keyboard, and maps it back to `capslock` on the Model 100; a SteamOS-only install task `install/tasks/52_configure_keyboard_remap.sh` that installs the hwdb file from the repository and switches on the xkb option `fkeys:basic_13-24`; its `run_task` line in `install.sh`. The `STOW` comment for `keyboard-remap` says that the package is for macOS and that Linux gets its files unused.

## Out of scope

- A new place for the parentheses (follow-up issue).
- The rest of issue #13: the Kaleidoscope sketches, the Model 01 configuration, the way-back firmware, the Kaleidoscope fork.
- The Zed keymap: Zed keeps its `; ` sequences.
- `.vimrc`.
- An F14 key.
- A `terminal` section in herdr-app `keys.json` that passes F13 to programs.
- NAVIGATION and MEDIA layers, including NAVIGATION's row-1 mod-taps (`LCTL_T(DV_GRV)`, `LGUI_T(DV_EQL)`, `LALT_T(DV_SLSH)`): that layer has its plain mods on the home row already.
- Tap-hold and home-row mods on the Mac keyboards: every macOS tool for them (Karabiner, KMonad, kanata) needs the driver the MDM blocks, and Etienne does not ask Nedap IT for an exception.
- A right-pinky F13 on the Mac keyboards.
- Logging during everyday typing; the typing profile only runs in its debug build.
- The old `;`+space key: r3c6 stays Ctrl+S.
- Linux desktops other than KDE Plasma, SteamOS Game Mode, and Debian machines: the task runs on SteamOS only.
- Tap-hold on Linux keyboards (keyd can, but SteamOS updates remove it).
- A SteamOS check before PR 2 opens: Etienne checks SteamOS after the merge, and the PR body lists it as not yet run.

## Acceptance criteria

- Typing the practice text on the `TYPING_PROFILE` build and running `bin/typing-profile` on the log prints the gaps, overlaps and tap lengths per finger and three suggested timing values.
- The default build logs no key events: it has no `typing_profile` code, and `qmk console` shows no `tp` lines while typing. (The Model 100 keyboard definition turns the console on in every build, `keyboard.json:117` in the QMK checkout.)
- Holding the Model 100's left home-row outer key and tapping space opens Space finder; tapping that key alone types `(`.
- Holding the right home-row outer key and tapping `a` then `n` moves to the next agent; tapping it alone types `-`; typing `well-known` and `foo(bar)` at speed gives exactly that text, with no F13.
- Holding the right F13 key and tapping space (same hand) types `- `: same-hand chords use the opposite F13, like Shift.
- Holding `a` and tapping `d` gives Ctrl+D; typing `the`, `on`, `sh`, `claude` and `he` at speed, also straight after a pause, gives those letters with no mods and no stray capitals.
- Typing `word?` and `Hello` with home-row Shift gives `word?` and `Hello`.
- Holding the left palm key and tapping the `e` position types `3`; typing `10-5` fast on NUMBERS gives `10-5`, with no mod and no F13.
- In herdr-app, F13 then `t` opens a tab; `; t` typed in a terminal pane reaches the terminal as `; t`.
- In neovim normal mode, `; b d` deletes the buffer (today Space `b d`), and Space no longer starts a leader sequence.
- On the Jomaa and the built-in keyboard, Caps Lock sends F13 (it no longer toggles Caps Lock); holding it and tapping space opens Space finder; the `-` key types `-`. After the Jomaa reconnects, Caps Lock sends F13 again within 15 s.
- The Model 100's own Caps Lock (NAVIGATION layer) still toggles Caps Lock.
- On SteamOS, after the install task and a new login: on the Jomaa, Caps Lock held with space opens Space finder in herdr-app, and Caps Lock no longer toggles Caps Lock. A keyboard that was never listed, plugged in later, behaves the same.
- On SteamOS, holding the Model 100's left F13 key and tapping space opens Space finder, and its NAVIGATION Caps Lock still toggles Caps Lock.
- On SteamOS, `wev` (or `xev`) shows the keysym `F13`, not `XF86Tools`, for Caps Lock on the Jomaa and for the Model 100's F13 key.
- Running the install task a second time changes nothing and keeps the other options in `kxkbrc`.
- `qmk compile -kb keyboardio/model100 -km eirvandelden` builds, and keyboardio-config holds no parity tool or Chrysalis file.

## Decisions

- The `;`+space key is dropped for a dedicated F13 leader — Etienne likes F13 as the prefix.
- Key chords over tap sequences: F13 held with the next key — Etienne's preference; the spike shows herdr-app takes both.
- Both F13 keys sit on the same height, the home row — Etienne: "f13 needs to be on the same height on both keyboards".
- The right F13 is a hold on `-` — "tap still gives - and hold gives f13".
- The left F13 is a hold on `(`, mirroring the right — `(` keeps its place.
- The parentheses move splits off into a new issue — "i still want a better location for parenthesis, but maybe not now".
- F13 is only the herdr-app leader — Etienne confirmed it in the main session (2026-12-11).
- Neovim's leader moves from Space to `;`, and Zed keeps `;` — Etienne (2026-12-11): "move neovim and zed to ; as a leader, so i dont have to relearn as much". This replaces the earlier decisions "Neovim keeps Space" and "Zed moves to F13"; `;` is free in neovim once herdr-app moves to F13.
- Tap-hold on the Jomaa and the built-in keyboard with Karabiner-Elements (new dependency, approved) — hidutil cannot tap-hold.
- Caps Lock tap keeps Caps Lock on the Mac keyboards — no reason given. Replaced 2026-12-11, see below.
- Karabiner leaves out the Model 100 — its firmware already tap-holds; this replaces the earlier "remap every keyboard".
- Same-hand F13 chords use the opposite F13 key; Chordal Hold stays on for both — no accidental F13 while typing `-` in a word.
- Home-row mods move back to the home row, keeping the roll rule — Etienne wants the mods on the home row; the roll rule stops the "claude" bug.
- NUMBERS is reworked too: digits with mods on the home row — mods on the home row on BASE and NUMBERS; NAVIGATION already has plain mods on its home row.
- Firmware design B (robust) — no `((((` repeat, and home-row rolls get host tests.
- `TAPPING_TERM` rises to 250 ms — QMK's home-row-mod starting point, and the old Kaleidoscope value.
- Digits join the Flow Tap key set — fast numbers on NUMBERS never trigger mods or F13.
- Home-row Shift gets tuned to Etienne's typing — "loads of people use shift on the homerow, so why wouldnt it work for me?"
- Timing comes from a recording of Etienne's typing, as phase 1 of this plan — "can we record that and use that to configure my keyboard".
- Remove the parity tool and the Chrysalis files in PR 1 — the tool compares with the frozen Chrysalis layout, so every deliberate change breaks it.
- One plan with ordered phases and one PR per repository — Etienne: "just one change".
- The dotfiles worktree commits a copy of the accepted plan — each repository runs the normal stage chain with one plan text.
- Autonomous delivery, no Codex review — the critique and review run with Claude.
- Delivery stops for a keyboard check before PR 1 opens — host tests cannot judge typing feel.
- Claude reinstalls `qmk`, installs Karabiner and runs `stow karabiner` — Etienne approved these.
- Use `hidutil` in the meantime — Etienne (2026-12-11): "lets use hidutil in the meantime", after the MDM blocked Karabiner's driver; KMonad needs the same driver. Caps Lock sends F13 on the Mac keyboards and no longer toggles Caps Lock; `-` stays plain. Etienne (2026-12-11): "we are not asking IT for an exception", so `hidutil` stays the solution on this Mac, with no follow-up issue.
- Make Caps Lock send F13 on the Mac keyboards, giving up Control on Caps Lock there — Etienne (2026-12-11), when the macOS Modifier Keys setting (Caps Lock → Control) turned out to override `hidutil`. Etienne set Caps Lock → Caps Lock for both keyboards.
- If the keyboard check shows home-row mod misfires after two tuning rounds of `SHIFT_FLOW_TAP_TERM`, PR 1 ships the F13 keys and the typing profile with the mods kept on row 1 and NUMBERS unchanged, and the PR body says so — the F13 keys must not wait for the mods.
- Design agreed by Etienne (2026-12-10): design B, phases 0–3.
- Map Caps Lock to F13 on Linux too (2026-12-18), after the review found that Linux loses every leader shortcut — one leader on every keyboard and system.
- On Linux, map every keyboard except the Model 100, the Jomaa included — Etienne picked both the Jomaa and "every other keyboard"; no reason given.
- Use a udev hwdb rule, not keyd — no new dependency, and it survives SteamOS updates.
- Plan the xkb override now, without a spike on SteamOS — no reason given.
- Switch the override on as an xkb option through KDE's `kxkbrc` — it shows in KDE's keyboard settings and can be switched off there. Etienne picked a custom option `custom:f13`; the critique (2026-12-18) found the built-in `fkeys:basic_13-24`, which meets that rationale with no files of its own, so the plan uses it. Etienne confirms this at acceptance.
- Deliver PR 2 now and check SteamOS after the merge — no reason given.

## Open questions

None.

## Design

### Domain terms

- **Leader**: the key that starts every herdr-app shortcut sequence. Changes from `;` to F13 (dotfiles `GLOSSARY.md`). Zed and neovim use `;` as their own leader.
- **F13 key**: a base-layer `LT(0, kc)` key that types its symbol on a tap and holds F13 on a hold: `LPRN_F13` (r2c0, `(`) and `MINS_F13` (r2c13, `-`).
- **Tap-hold key**: a mod-tap or a layer-tap. `tap_hold.c` checks it with a local `is_tap_hold(keycode)` (`IS_QK_MOD_TAP || IS_QK_LAYER_TAP`), because QMK's `is_mt_or_lt` is `static`. The roll rule now counts these, not only mod-taps.
- **Home-row mod**: a mod-tap on base row 2 (`a` Ctrl, `o` Alt, `e` Cmd, `u` Shift / `h` Shift, `t` Cmd, `n` Alt, `s` Ctrl), or on NUMBERS row 2 with digits.
- **Shift Flow Tap window**: the Flow Tap time for Shift mod-taps (`SHIFT_FLOW_TAP_TERM`), separate from `FLOW_TAP_TERM`.
- **Keyboard remap**: the Mac and SteamOS setup that makes Caps Lock send F13 on every keyboard except the Model 100 (the `keyboard-remap` stow package on macOS, the hwdb file and install task on SteamOS). New term for dotfiles' `GLOSSARY.md`.
- **Typing profile**: the timing statistics of Etienne's typing, from a console log of the `TYPING_PROFILE` debug build.
- Existing terms from `docs/qmk-migration.md` keep their meaning: dual-use key, roll, nested press (ABBA), rolling keys (ABAB), Chordal Hold, Flow Tap, Permissive Hold.
- keyboardio-config has no glossary file; on acceptance the terms above go into a new `GLOSSARY.md` there, and Leader into dotfiles' `GLOSSARY.md` in phase 3.

### Diagrams

```mermaid
sequenceDiagram
  participant QMK as QMK action_tapping
  participant Pre as pre_process_record_user (keymap.c)
  participant TH as tap_hold.c
  participant Prof as typing_profile.c (debug build only)
  participant PRU as process_record_user (keymap.c)
  QMK ->> Pre: raw key event, press order
  Pre ->> TH: tap_hold_track_event(keycode, record)
  Pre ->> Prof: typing_profile_log(record)
  QMK ->> TH: is_flow_tap_key / get_flow_tap_term / get_permissive_hold / chordal_hold_handedness
  QMK ->> PRU: settled record (tap.count set)
  PRU ->> TH: tap_hold_process_record(keycode, record)
  TH -->> PRU: false for an F13 key, true otherwise
```

```mermaid
stateDiagram-v2
  [*] --> Tapped : press within the Flow Tap window after a Flow Tap key
  [*] --> Undecided : press otherwise
  Undecided --> Tapped : released first, same-hand key (Chordal Hold), or nested press during a same-hand roll
  Undecided --> Held : nested opposite-hand press (Permissive Hold) or TAPPING_TERM runs out
  Tapped --> [*] : F13 key sends one character on press; release ignored
  Held --> [*] : release unregisters F13
```

```mermaid
flowchart LR
  A[TYPING_PROFILE build] -->|qmk console| B[raw log: t, row, col, down/up]
  B --> C[bin/typing-profile]
  C --> D[gaps, overlaps, tap lengths per finger]
  D --> E[suggested TAPPING_TERM, FLOW_TAP_TERM, SHIFT_FLOW_TAP_TERM]
  E -->|Etienne confirms| F[config.h]
```

### Signatures

`tap_hold.h` — the keymap's dual-use keys and tap-hold rules:

```c
#include "keymap_extras/keymap_dvorak.h"

// LT() keeps only the low byte of its tap key, so `(` is stored as DV_9
// and tap_hold_process_record() sends DV_LPRN.
#define LPRN_F13 LT(0, DV_9)     // tap `(`, hold F13
#define MINS_F13 LT(0, DV_MINS)  // tap `-`, hold F13

// Call for every key event, in press order, from pre_process_record_user().
// Counts mod-taps and layer-taps in a same-hand roll.
void tap_hold_track_event(uint16_t keycode, keyrecord_t* record);

// Call from process_record_user(). A held F13 key registers F13 until release;
// a tapped F13 key or Shift mod-tap sends its character once and ignores the
// release, so it cannot auto-repeat. False for those keys, true otherwise.
bool tap_hold_process_record(uint16_t keycode, keyrecord_t* record);
```

QMK callbacks defined in `tap_hold.c`:

```c
char chordal_hold_handedness(keypos_t key);  // unchanged
bool is_flow_tap_key(uint16_t keycode);      // new: QMK's default body + digits + LPRN_F13, MINS_F13
uint16_t get_flow_tap_term(uint16_t keycode, keyrecord_t* record, uint16_t prev_keycode);
                                             // Shift mod-taps: SHIFT_FLOW_TAP_TERM; other flow keys: FLOW_TAP_TERM
bool get_permissive_hold(uint16_t keycode, keyrecord_t* record);  // unchanged body
```

`typing_profile.h` — the debug-build key-event log; compiled only with `TYPING_PROFILE = yes` in `rules.mk` (default `no`), which adds `SRC += typing_profile.c` and `OPT_DEFS += -DTYPING_PROFILE`. The console itself is already on in every Model 100 build:

```c
// Prints one line per raw key event: "tp <timer_read32 ms> <matrix row> <matrix col> <d|u>".
void typing_profile_log(keyrecord_t* record);
```

`keymap.c` calls it from `pre_process_record_user` under `#ifdef TYPING_PROFILE`, and gains `process_record_user` returning `tap_hold_process_record(keycode, record)`.

`bin/typing-profile` (Ruby) — `TypingProfile` reads a log and reports timing statistics:

```ruby
#: (IO log) -> TypingProfile
def self.read(log)
#: () -> Hash[Symbol, Integer]   # suggested :tapping_term, :flow_tap_term, :shift_flow_tap_term
def suggestions
#: () -> Array[String]           # report lines: per finger, median and 90th percentile of gaps, overlaps, tap lengths
def report
```

`TypingProfile::FINGERS` maps each QMK matrix position to a hand and finger: rows 0–3 are the left half, rows 4–7 the right half, column 7 of the left half and column 0 of the right half are the outer columns (`keyboard.json` layout in the QMK checkout).

Not checked: keyboardio-config has no Steep or RBS setup; the `#:` comments document the Ruby signatures only.

Superseded 2026-12-11 by `keyboard-remap` (see In scope). Karabiner (dotfiles, configuration, kept on branch `karabiner-tap-hold`): two complex-modification rules with a `device_if` condition for the built-in keyboard (`is_built_in_keyboard`) and the Jomaa (`vendor_id`/`product_id`, read before the install from `hidutil list` or System Information), and a `devices` entry that ignores the Model 100. The implementer checks the Karabiner documentation for the tap-hold pattern (`to_if_alone`, `to_if_held_down`, `to_delayed_action`) that keeps `-` on a fast roll, and records why it chose it.

Linux keyboard remap (update 2026-12-18), two layers:

```mermaid
flowchart LR
  caps[Caps Lock, scan code 70039 or 3a] -->|udev hwdb| f13code[KEY_F13]
  m100[Model 100 F13 key] --> f13code
  f13code -->|xkb option fkeys:basic_13-24| keysym[keysym F13]
  keysym --> herdr[herdr-app binding f13 ...]
```

- `install/hwdb/70-keyboard-remap.hwdb` (not stowed): records `evdev:input:b0003v*` (USB) and `evdev:input:b0005v*` (Bluetooth) set `KEYBOARD_KEY_70039=f13`; `evdev:atkbd:*` (a built-in AT keyboard) sets `KEYBOARD_KEY_3a=f13`; the last record, `evdev:input:b0003v3496p0006*` (the Model 100), sets `KEYBOARD_KEY_70039=capslock`. `70-` sorts after systemd's `60-keyboard.hwdb`.
- `52_configure_keyboard_remap.sh`: runs only when `determine_os` gives `SteamOS`, and logs a skip otherwise. It copies the hwdb file from the repository to `/etc/udev/hwdb.d/` with sudo only when it differs, then runs `sudo systemd-hwdb update` and `sudo udevadm trigger --subsystem-match=input --action=change`. With `kreadconfig6`/`kwriteconfig6` present, it merges `fkeys:basic_13-24` into `[Layout]` `Options` of `kxkbrc`, keeps the options already there, and sets `ResetOldOptions=true`. Without them it warns that Caps Lock now sends `XF86Tools` until the option is set by hand in KDE's keyboard settings. `install.sh` runs it after `51_configure_glow_style.sh`.

### Complexity

- Firmware: O(1) per key event — one F13 comparison, one switch in `is_flow_tap_key`, one bit operation in the roll tracker. No new RAM. A few hundred bytes of flash; the debug build adds the console.
- `bin/typing-profile`: O(n log n) in the number of log lines (sorting for percentiles); a practice session is a few thousand events.
- Queries: Not affected: no database.

### Invariants

- I1: an F13 key registers F13 only when QMK settles it as held (`tap.count == 0`), and its release always unregisters F13 — `tap_hold_process_record`.
- I2: a tap of an F13 key or a Shift mod-tap sends exactly one character (`(` with Shift, `-`, `u` or `h` without), never F13 or Shift, and never holds the character down — `tap_hold_process_record`.
- I3: an F13 key pressed within `FLOW_TAP_TERM` after a Flow Tap key, with no Ctrl, Alt or Cmd held, is a tap — `is_flow_tap_key`.
- I4: a Shift mod-tap pressed within `SHIFT_FLOW_TAP_TERM` after a Flow Tap key is a tap; after that window it can be held — `get_flow_tap_term`.
- I5: when a tap-hold key is pressed while a same-hand tap-hold key is down, both lose Permissive Hold until their next press — `tap_hold_track_event` / `get_permissive_hold`.
- I6: `tap_hold_process_record` returns true for every key that is not an F13 key.
- I7: the default build has no `typing_profile` code and no `-DTYPING_PROFILE` — `TYPING_PROFILE ?= no` in `rules.mk`.
- I8: the Model 100 never gets a Caps Lock mapping, on macOS or Linux — `keyboard-remap`'s device list on macOS; the last hwdb record on Linux.
- I9: the install task keeps every `kxkbrc` option that was there before, adds `fkeys:basic_13-24` only once, and sets `ResetOldOptions=true` — `52_configure_keyboard_remap.sh`.
- I10: the install task changes nothing outside SteamOS — `52_configure_keyboard_remap.sh`.

### Alternatives

- **Design A, smallest** (rejected): register/unregister taps and a special case in `get_flow_tap_term`; fewer lines, but a flow-tapped `(` held down repeats (`((((`, the `ppp/` symptom), and no home-row roll tests.
- **Dedicated F13 keys without tap** (rejected): `(` and `-` would need new places.
- **Tap Dance or a custom `SAFE_RANGE` keycode with its own timer** (rejected): needs a feature flag and loses Chordal Hold, Flow Tap and Permissive Hold.
- **Shift kept out of Flow Tap** (rejected): nested presses inside `u`/`h` give capitals (`tE`).
- **hidutil + LaunchAgent** (rejected at first: cannot tap-hold; chosen 2026-12-11 for Caps Lock → F13, because the MDM blocks Karabiner's driver).
- **Always-on key logging** (rejected): a permanent keylogger in the daily firmware.
- **keyd on Linux** (rejected): could tap-hold Caps Lock, but is a new package and a SteamOS update removes it.
- **hwdb that names each keyboard** (rejected): Etienne wants every keyboard but the Model 100, so the hwdb maps all and excludes one.
- **Duplicate `keys.json` bindings under the Linux name (`xf86tools …`)** (rejected): every leader binding twice, and the names differ per system.
- **xkb override applied to every layout without an option** (rejected): cannot be switched off in KDE's settings.
- **A custom option `custom:f13` in stowed `~/.config/xkb` rules and symbols** (replaced after the critique): needs its own `evdev.xml` to show in KDE's settings, and the X server ignores user rules in a Plasma X11 session; `fkeys:basic_13-24` has neither problem.

## Design decisions

- The typing-profile log is printed in `pre_process_record_user`, so it sees raw presses before any tap-hold decision; the recording runs on today's layout (mods on row 1), so home-row letters are plain keys and their rolls are natural.
- `bin/typing-profile` only suggests values; Etienne confirms them at the phase 1 stop before they replace the starting values.
- `tap_hold.c` keeps all tap-hold logic in one module (about 130 lines after the change), so `rules.mk`, `test.mk` and `bin/tap-hold-test` stay as they are for phase 2. `typing_profile.c` is a separate module because it is debug-only.
- NUMBERS r2c13 stays transparent, so `MINS_F13` also works on NUMBERS; digits in Flow Tap protect `10-5`.
- Ruby tests for `bin/typing-profile` live in `test/typing_profile/`; they run with `ruby -Ilib -Itest -e 'ARGV.each { |file| require File.expand_path(file) }' test/typing_profile/*_test.rb`.

## Integration points

- QMK core: `process_record_user`, `pre_process_record_user`, `LT()`, `tap_code16`, `register_code16`, `is_flow_tap_key`, `get_flow_tap_term`, Chordal Hold, Permissive Hold, the console (`CONSOLE_ENABLE`, `uprintf`, `qmk console`).
- QMK host test framework through `bin/tap-hold-test`.
- herdr-app `keys.json` live reload; escape hatch for a bad binding: `ctrl-alt-shift-escape`.
- Neovim (LazyVim), `hidutil` and launchd, Homebrew, GNU Stow.
- Linux: udev hwdb (`systemd-hwdb`, `udevadm`), xkeyboard-config `fkeys:basic_13-24`, KDE Plasma `kxkbrc` (`kreadconfig6`, `kwriteconfig6`), `install.sh`.
- GitHub: the parentheses issue on eirvandelden/keyboardio-config, approved text:

  > Title: Find a better place for the parentheses
  >
  > The left home-row outer key types `(` on tap and F13 on hold. NUMBERS has `(` `)` under the right ring and pinky. Neither is comfortable for Ruby, Markdown, JavaScript and LaTeX.
  >
  > Ideas: a palm-key symbol layer after Getreuer's "Designing a Symbol Layer" (https://getreuer.info/posts/keyboards/symbol-layer/), or combos.
  >
  > Done when `(` and `)` sit on a layer or keys that Etienne picks, and the keymap builds.

## Files that change

keyboardio-config (PR 1):

- `keyboards/keyboardio/model100/keymaps/eirvandelden/keymap.c` — BASE and NUMBERS layers, `process_record_user`, the `TYPING_PROFILE` call.
- `…/tap_hold.h`, `…/tap_hold.c` — F13 keys, `tap_hold_process_record`, `is_flow_tap_key`, `get_flow_tap_term`, widened roll rule.
- `…/typing_profile.h`, `…/typing_profile.c` (new) — the debug log.
- `…/config.h` — `TAPPING_TERM`, `SHIFT_FLOW_TAP_TERM`, confirmed values.
- `…/rules.mk` — `TYPING_PROFILE ?= no` and its conditional `SRC += typing_profile.c` and `OPT_DEFS += -DTYPING_PROFILE`.
- `test/tap_hold/test_keymap.c` — `process_record_user`.
- `test/tap_hold/test_tap_hold.cpp` — fixture records mods per typed key; new tests; `ShiftAfterLetterStillShifts` changes on purpose: its Shift press moves past `SHIFT_FLOW_TAP_TERM`.
- `bin/typing-profile`, `lib/typing_profile.rb` (new), `test/typing_profile/typing_profile_test.rb` (new), `test/typing_profile/fixtures/*.log` (new, synthetic).
- `docs/typing-practice.md` (new); `docs/qmk-migration.md` — typing profile, F13 keys, home-row mods, timing, the Shift Flow Tap window and its one-shot tap (rewrites the `ppp/` paragraph in "Dual-use timing"), parity text removed.
- `GLOSSARY.md` (new) — the domain terms above.
- Removed: `bin/keymap-parity`, `lib/keymap_parity.rb`, `lib/keymap_parity/`, `test/keymap_parity/`, `Chrysalis_Keyboardio-Model-100_layout.json`, `Chrysalis_Keyboardio-Model-01_layout.json`, `Chrysalis.pdf`.

dotfiles (PR 2):

- `docs/changes/semicolon-space-key/plan.md` (copy of the accepted plan).
- `herdr-app/.config/herdr-app/keys.json`, `test/herdr_app_keys_test.rb`, `GLOSSARY.md`, `herdr-app/.config/herdr-app/scripts/hand-off-plan.sh`, `herdr-app/.local/share/herdr-app-pane/panes.rb`, `agents/.agents/skills/dotfiles-maintenance/references/herdr-app-cores.md`, `agents/.agents/skills/plan/SKILL.md`.
- `neovim/.config/nvim/lua/config/options.lua`, `neovim/.config/nvim/lua/config/keymaps.lua`.
- `packages.conf` (`STOW`); `keyboard-remap/.local/bin/keyboard-remap`, `keyboard-remap/Library/LaunchAgents/family.vandelden.keyboard-remap.plist` (new stow package); `test/keyboard_remap_test.rb`.
- `install/hwdb/70-keyboard-remap.hwdb` (new); `install/tasks/52_configure_keyboard_remap.sh` (new); `install.sh` (`run_task` line); `test/keyboard_remap_linux_test.rb` (new); `GLOSSARY.md` (Keyboard remap); `packages.conf` (`STOW` comment); `herdr-app-cores.md` (Linux paragraph).

## Order of work

Phase 0:

1. `brew reinstall qmk`; `qmk --version`; `qmk config -ro user.qmk_home`. Stop and ask if it still fails.
2. `gh issue create` with the approved parentheses text.

Phase 1 (keyboardio-config worktree `semicolon-space-key`):

3. Write `test/typing_profile/typing_profile_test.rb` (requires only `minitest/autorun` and `typing_profile`) for `TypingProfile.read` and `#report` on a synthetic log; run it, watch it fail.
4. Build `lib/typing_profile.rb` and `bin/typing-profile` until green; add `#suggestions` tests and code.
5. Add `typing_profile.c`/`.h`, the `rules.mk` option and the `keymap.c` call; `qmk compile` the default and the `-e TYPING_PROFILE=yes` build; check that the default build compiles no `typing_profile.o` and has no `-DTYPING_PROFILE`.
6. Write `docs/typing-practice.md`.
7. Stop for Etienne: flash the debug build, run `qmk console` into a log file outside the repository, type the practice text, flash the default build back, run `bin/typing-profile < log`, confirm the values, delete the raw log.

Phase 2:

8. Remove the parity tool, `test/test_helper.rb` and the Chrysalis files; update `docs/qmk-migration.md`.
9. Write the F13 host tests (`F13KeyTapTypesLeftParen` first), wire `test_keymap.c`; run `bin/tap-hold-test --gtest_filter='TapHold.F13*'`, watch them fail.
10. Add `LPRN_F13`/`MINS_F13` and `tap_hold_process_record`; make them pass.
11. Write the Flow Tap, Shift window, Shift one-shot tap, digit and roll tests, and move `ShiftAfterLetterStillShifts`'s Shift press past the Shift window; implement `is_flow_tap_key`, `get_flow_tap_term`, the Shift one-shot tap and the widened roll rule (`is_tap_hold`).
12. Write the home-row roll tests; change `keymap.c` (BASE, NUMBERS) and `config.h` with the confirmed values; run the full `bin/tap-hold-test` and `qmk compile`.
13. Update `docs/qmk-migration.md`; add `GLOSSARY.md`; run `clang-format --dry-run` on the C files and `rubocop` on the Ruby files.
14. Stop for the keyboard check: Etienne flashes and types the checklist (`claude`, `the`, `he`, `un`, `word?`, `Hello`, `well-known`, `foo(bar)`, `10-5`, left palm + `e` position gives `3`, left F13+space, right F13+space gives `- `, right F13 + `a n`, Ctrl+D, NAVIGATION Caps Lock toggles Caps Lock, holding `u` does not repeat). Tune `SHIFT_FLOW_TAP_TERM` on his report, with the tests kept green, at most two rounds. If misfires remain, revert the home-row move and the NUMBERS swap (mods stay on row 1), keep the F13 keys and the typing profile, and say so in the PR body. Record the evidence.
15. Review, then deliver PR 1.

Phase 3 (dotfiles worktree `semicolon-space-key`):

16. Commit the copy of the accepted plan.
17. Change `test/herdr_app_keys_test.rb` to the `f13 ` sequences; run it, watch it fail; change `keys.json`; run it green.
18. Update `GLOSSARY.md`, the script and test comments, the two skill files, and the neovim leader; `grep -rnE '`; (shift-)?[^`]+`' --exclude-dir=.worktrees --exclude-dir=.git .` lists every remaining hit, and each one must be a false positive, such as a closing backtick followed by `;`, or a description of Zed's or neovim's own `;` leader; check in neovim that `:lua print(vim.g.mapleader)` prints `;`, that `:map ;` lists no plugin mapping that shadows the leader, and that `; b d` deletes the buffer; stop and ask if a plugin takes `;`.
19. (Updated 2026-12-11.) Karabiner was installed and its driver blocked by the MDM; it is unstowed, uninstalled and kept on branch `karabiner-tap-hold`. Write `test/keyboard_remap_test.rb` and the `keyboard-remap` package; add it to `STOW`; `stow keyboard-remap` from the worktree and `launchctl bootstrap` its LaunchAgent; Etienne sets Modifier Keys › Caps Lock to Caps Lock for both keyboards. After the merge, `stow -R keyboard-remap` from `~/Developer/dotfiles`.
    - (Added 2026-12-18.) Write `test/keyboard_remap_linux_test.rb` for the hwdb file and the install task; run it, watch it fail. Add the hwdb file, `52_configure_keyboard_remap.sh` and its `run_task` line in `install.sh` until green; run `test/install_tasks_test.rb`. Add **Keyboard remap** to `GLOSSARY.md`; update the `STOW` comment and the Linux paragraph of `herdr-app-cores.md`, which today calls `f13` + arrow the Linux fallback.
20. Check in herdr-app (F13 then `t` opens a tab; `; t` typed in a terminal pane reaches it) and neovim, and on the Jomaa and the built-in keyboard; record the evidence; review; deliver PR 2, with the SteamOS checks listed as not yet run.
21. After the merge, on SteamOS (Etienne): `grep basic_13-24 /usr/share/X11/xkb/rules/evdev.lst` finds the option; pull `main`, run `install/tasks/52_configure_keyboard_remap.sh`, log out and in, and run the SteamOS checks under Proof. A failure becomes a new issue.

## Risks

- Home-row mods misfire in fast typing; the typing profile, the widened roll rule, Flow Tap and the keyboard check reduce it, and `SHIFT_FLOW_TAP_TERM` stays tunable.
- F13 is not available within the Flow Tap window after typing a letter; a deliberate F13 chord needs a short pause.
- `(` and `-` no longer auto-repeat.
- A same-hand F13 + mod chord needs both keys held for `TAPPING_TERM`.
- The typing log is a keylogger: only a practice text, only the debug build, raw log deleted after analysis.
- The host tests do not compile `keymap.c`; key positions and the `process_record_user` call are checked by `qmk compile` and the keyboard check.
- The `hidutil` mapping is lost when the Jomaa reconnects; the LaunchAgent restores it within 15 s. A macOS Modifier Keys setting for Caps Lock overrides it.
- A neovim plugin may map `;` itself and shadow the leader; step 18 checks `:map ;` and stops if one does. Neovim loses `;` (repeat `f`/`t`), which the herdr-app reservation already took.
- A bad herdr-app binding can lock the window; `ctrl-alt-shift-escape` is the escape.
- Linux ships unchecked: no SteamOS check runs before PR 2. If SteamOS's xkeyboard-config lacks `fkeys:basic_13-24`, or herdr-app (gpui) names the `F13` keysym differently from `f13`, the leader stays broken on SteamOS until a follow-up.
- If hwdb merges records in a different order than planned, the Model 100's NAVIGATION Caps Lock sends F13 on Linux; `systemd-hwdb query` on SteamOS shows it.
- A catch-all hwdb record also maps Caps Lock on keyboards Etienne does not own but plugs in, such as a borrowed one; this is intended.
- `kxkbrc` is KDE's own file; a later KDE settings change may drop `fkeys:basic_13-24`. Running the task again restores it.
- `keyboard-remap` stays in the cross-platform `STOW` list, so Linux gets `~/.local/bin/keyboard-remap` (a `hidutil` script that fails there) and `~/Library/LaunchAgents/…`, both unused. The `STOW` comment says so.
- Ctrl+S remains at r3c6; nothing else is removed.

## Proof

Phase 1:

- `bin/typing-profile` prints gaps, overlaps, tap lengths and three suggestions → `test/typing_profile/typing_profile_test.rb` `test_report_lists_gaps_overlaps_and_tap_lengths_per_finger`, `test_suggestions_derive_from_the_measured_percentiles`
- The default build logs no key events → check: `qmk compile -kb keyboardio/model100 -km eirvandelden` builds no `typing_profile.o` and passes no `-DTYPING_PROFILE`; Etienne's `qmk console` shows no `tp` lines on the default build
- The debug build prints raw events → check: Etienne's recording session log

Phase 2:

- Left F13 key: tap types `(` → `test/tap_hold/test_tap_hold.cpp` `TapHold.F13KeyTapTypesLeftParen`
- Right F13 key: tap types `-` → `TapHold.F13KeyTapTypesMinus`
- Held F13 key sends F13 until release → `TapHold.F13KeyHeldAloneSendsF13`, `TapHold.F13KeyWithOppositeHandKeySendsF13Chord`
- Same-hand chord types the symbol → `TapHold.F13KeyWithSameHandKeyTypesParen`, `TapHold.F13KeyWithSameHandKeyTypesMinus`
- `well-known` and `foo(bar)` fast never send F13 → `TapHold.WellKnownFastNeverSendsF13`, `TapHold.FooParenBarFastNeverSendsF13`, `TapHold.ParenRollAfterPauseNeverSendsF13`
- Home-row rolls type letters → `TapHold.TheRollAfterPauseTypesLetters`, `TapHold.TheAfterSpaceTypesLetters`, `TapHold.OnRollTypesLetters`, `TapHold.SameHandHomeRowPairsTypeLetters`, `TapHold.ShRollWithNestedLeftKeyTypesLetters`
- Ctrl+D from `a` held → `TapHold.HomeRowCtrlChordSendsCtrl`
- No stray capital in fast rolls; deliberate Shift after the window → `TapHold.HomeRowShiftInsideShiftWindowTypesLetter`, `TapHold.HomeRowShiftAfterShiftWindowShifts`
- `10-5` fast gives no mod and no F13 → `TapHold.DigitsFastNeverTriggerModsOrF13`
- Invariant I2, one character per tap, enforced by `tap_hold_process_record` → `TapHold.FlowTappedF13KeySendsOneCharacterWhileHeld`, `TapHold.FlowTappedShiftHeldDoesNotRepeat`
- Invariant I3/I4, Flow Tap set and windows, enforced by `is_flow_tap_key`/`get_flow_tap_term` → `TapHold.IsFlowTapKeyAcceptsF13KeysDigitsAndLetters`, `TapHold.GetFlowTapTermGivesShiftItsOwnWindow`, `TapHold.ModTapAfterMinusIsFlowTapped`
- Invariant I6, other keys pass through → `TapHold.ProcessRecordPassesOtherKeysThrough`
- The existing `TapHold` tests stay green (roll rule, Claude cases), except `ShiftAfterLetterStillShifts`, which changes on purpose: its Shift press moves past the Shift window
- Keymap builds, no parity tool or Chrysalis file → check: `qmk compile -kb keyboardio/model100 -km eirvandelden` exits 0; `ls bin lib test` shows no parity file
- Typing feel, palm + `e` gives `3`, right F13 + space gives `- `, NAVIGATION Caps Lock still toggles Caps Lock → check: Etienne's keyboard-check checklist (step 14), recorded with `delivery-evidence`

Phase 3:

- herdr-app F13 sequences, `; ;` gone → `test/herdr_app_keys_test.rb` (updated expected sequences)
- F13 then `t` opens a tab in herdr-app; `; t` typed in a terminal pane reaches the terminal; neovim `; b d` deletes the buffer; no herdr-app `; x` sequence left in the docs → check: manual and the step 18 grep, recorded with `delivery-evidence`
- Mac keyboards: Caps Lock sends F13, Model 100 never mapped → `test/keyboard_remap_test.rb`; check: `hidutil property --get UserKeyMapping` and the key tester on the Jomaa and the built-in keyboard, recorded with `delivery-evidence`

Linux (update 2026-12-18):

- Caps Lock sends F13 on every keyboard but the Model 100 → `test/keyboard_remap_linux_test.rb` `test_the_hwdb_maps_caps_lock_to_f13_on_usb_bluetooth_and_built_in_keyboards`, `test_the_hwdb_gives_the_model_100_caps_lock_back_in_its_last_record`
- F13 reaches herdr-app as `f13` → `test_the_task_adds_the_f13_xkb_option_to_kxkbrc`; check: Etienne's `wev` output on SteamOS (step 21)
- `install.sh` runs the task → `test_install_runs_the_keyboard_remap_task`
- Invariant I9, existing `kxkbrc` options kept and `ResetOldOptions=true`, enforced by `52_configure_keyboard_remap.sh` → `test_the_task_keeps_other_kxkbrc_options_and_sets_reset_old_options`, `test_a_second_run_changes_nothing`
- Invariant I10, nothing outside SteamOS → `test_the_task_skips_on_macos_and_debian`
- No KDE tools: the hwdb installs and the task warns → `test_without_kwriteconfig6_the_task_warns`
- SteamOS behaviour (`evdev.lst` lists `fkeys:basic_13-24`, Jomaa Caps Lock + space opens Space finder, Model 100 F13 + space opens it, Model 100 Caps Lock toggles Caps Lock, `wev` shows `F13`, `systemd-hwdb query` for `3496:0006` shows `capslock`) → check: Etienne on SteamOS after the merge (step 21); not run before PR 2

Per changed file, the unit tests expected:

- `tap_hold.c`: `TapHold.FlowTappedShiftHeldDoesNotRepeat`, `TapHold.IsFlowTapKeyAcceptsF13KeysDigitsAndLetters`, `TapHold.GetFlowTapTermGivesShiftItsOwnWindow`, `TapHold.ProcessRecordPassesOtherKeysThrough`, plus the integration tests above.
- `lib/typing_profile.rb`: `test_read_parses_down_and_up_events`, `test_read_accepts_lines_with_the_qmk_console_prefix`, `test_read_skips_lines_that_are_not_key_events`, `test_fingers_map_every_matrix_position_to_a_hand_and_finger`, `test_report_lists_gaps_overlaps_and_tap_lengths_per_finger`, `test_suggestions_derive_from_the_measured_percentiles`, `test_empty_log_is_refused_with_a_readable_message`.
- `typing_profile.c`: no host test (debug-only print); checked by the recording session.
- `install/tasks/52_configure_keyboard_remap.sh`: the task tests above, run against a scratch `$HOME` with `OS_RELEASE_FILE` pointing at a SteamOS or Debian `os-release`, a scratch `/etc` target, and stub `sudo`, `systemd-hwdb` and `udevadm` that log their calls. The `kreadconfig6`/`kwriteconfig6` stubs read and write a real INI `[Layout]` section in the scratch `~/.config/kxkbrc`; the tests assert on that file's contents.

Test setup: host tests use QMK's `TestFixture` and `KeymapKey` with the real keycodes (`LPRN_F13`, `MINS_F13`, the home-row mod-taps) on test rows 0–1 (left) and 2–3 (right); the fixture records the mods byte with each typed key; F13 tests assert that `KC_F13` and Ctrl/Alt/Cmd are absent, not that all mods are 0 (the `(` tap carries Shift). Ruby tests use small synthetic logs in `test/typing_profile/fixtures/`, never a real recording.

---
Domain skills applied: software-design, diagrams, glossary, dependencies (Karabiner, approved, then removed; keyd rejected).

## Critique

### Round 1 (Claude, opus, fresh session)

- The Shift Flow Tap window brings back `ppp/` repeat for a flow-tapped `u`/`h` held down, and breaks `ShiftAfterLetterStillShifts` (`test/tap_hold/test_tap_hold.cpp:284-314`) while the Proof claimed all existing tests stay green → fixed (I2 and `tap_hold_process_record` now cover Shift mod-taps as one-shot taps; `TapHold.FlowTappedShiftHeldDoesNotRepeat` added; `ShiftAfterLetterStillShifts` named as changing on purpose; the `ppp/` paragraph in `docs/qmk-migration.md` is rewritten)
- The Model 100 keyboard definition turns the console on in every build (`keyboard.json:117`), so "default build has no console" cannot pass, and `#ifdef TYPING_PROFILE` needs `OPT_DEFS` → fixed (I7, step 5, the acceptance criterion and the Proof now check for no `typing_profile.o`, no `-DTYPING_PROFILE` and no `tp` lines; `rules.mk` adds `OPT_DEFS += -DTYPING_PROFILE`)
- QMK's `is_mt_or_lt` is `static` in `action_tapping.c:86` and cannot be called from `tap_hold.c` → fixed (the design names a local `is_tap_hold` with `IS_QK_MOD_TAP || IS_QK_LAYER_TAP`)
- Stowing a single `karabiner.json` conflicts with files Karabiner writes, step 19 had the wrong order, `STOW` was missing, and `device_if` does not stop Karabiner grabbing the Model 100 → fixed (the package links the whole directory with `automatic_backups/` gitignored; `karabiner` joins `STOW`; device IDs are read before the install; stow runs before the first Karabiner start; the Model 100 is ignored under `devices`)
- Several dotfiles files quote `; x` leader sequences that the plan did not name → fixed (`herdr-app-cores.md`, `agents/.agents/skills/plan/SKILL.md` and the test comments are added; step 18 runs a grep and reviews every hit)
- The log format did not name a timer (the 16-bit event time wraps every 65.5 s), had no matrix-to-finger mapping, ignored the `qmk console` prefix, and mixed LAYOUT names with matrix coordinates → fixed (`timer_read32`; `TypingProfile::FINGERS`; a console-prefix parser test; matrix coordinates next to the r/c names)
- Four acceptance criteria had no Proof line (NAVIGATION Caps Lock, `; t` in a terminal, palm + `e` gives `3`, right F13 + space) → fixed (added to the step 14 and step 20 checklists and to the Proof; `TapHold.F13KeyWithSameHandKeyTypesMinus` added)
- The NUMBERS decision gave "mods on the home row on every layer" as its reason while NAVIGATION keeps row-1 mod-taps → fixed (the reason now says BASE and NUMBERS; NAVIGATION's row-1 mod-taps are listed under Out of scope)
- Phase 1 tests could depend on `test/test_helper.rb`, which phase 2 deletes → fixed (the typing-profile tests require only `minitest/autorun` and `typing_profile`; step 8 deletes the helper without a condition)

### Round 2 (Claude, opus, fresh session, update 2026-12-18)

- `install.sh` runs a fixed `run_task` list, so a full install never runs `52_configure_keyboard_remap.sh` → fixed (the `run_task` line is in scope, in Files, in step 19, with `test_install_runs_the_keyboard_remap_task`)
- xkeyboard-config already has `fkeys:basic_13-24`, so the stowed `~/.config/xkb` rules and symbols are not needed → fixed (the plan uses `fkeys:basic_13-24`; step 21 first checks `evdev.lst` on SteamOS, because its source could not be fetched)
- `custom:f13` would not show in KDE's keyboard settings without an `evdev.xml`, against the decision's rationale → fixed (`fkeys:basic_13-24` shows there; the decision line records the replacement for Etienne to confirm)
- User xkb rules work only on Wayland; a Plasma X11 session ignores them → fixed (a system option works in both sessions)
- The task's Linux guard also reaches Debian, against the out-of-scope list → fixed (the task runs only when `determine_os` gives `SteamOS`; I10 and `test_the_task_skips_on_macos_and_debian` use `OS_RELEASE_FILE`)
- `ResetOldOptions` was left to the implementer → fixed (the design sets `ResetOldOptions=true`; I9 and its test cover it)
- Without `kwriteconfig6` the task silently installs only half the remap, and Caps Lock types `XF86Tools` → fixed (the task warns; `test_without_kwriteconfig6_the_task_warns`)
- The hwdb file needed a stow only so the task could copy it → fixed (it lives in `install/hwdb/` and is copied from the repository)
- macOS-only files land on SteamOS through `STOW` → fixed (the `STOW` comment and Risks name them as unused on Linux)
- The `kxkbrc` tests proved the stubs' call log, not the file → fixed (the stubs read and write a real INI file; the tests assert on its contents)
