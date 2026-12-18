# Delivery account: semicolon-space-key (dotfiles, PR 2)

## Behaviour delivered

- herdr-app's leader moves from `;` to F13: every `; ` sequence in `keys.json` is now `f13 `, and the `; ;` binding is gone. The glossary, the skills and the comments that quote leader sequences follow.
- Neovim's leader and local leader move from Space to `;`.
- macOS: Caps Lock sends F13 on the built-in keyboard and the Jomaa (`keyboard-remap` stow package: `hidutil` plus a LaunchAgent every 15 s). The Model 100 is never mapped.
- SteamOS: `install/tasks/52_configure_keyboard_remap.sh` (run by `install.sh`, SteamOS only) installs a udev hwdb file that maps Caps Lock to F13 on every keyboard except the Model 100, rebuilds the hwdb on every run, and adds the xkb option `fkeys:basic_13-24` to KDE's `kxkbrc`, keeping the other options.

## Evidence

- Tests: `bin/test`, 121 files, 0 failed (recorded fresh at 6ad48677).
- Lint: shellcheck (`-x -S warning`) and RuboCop clean on the changed files; the lefthook pre-commit and pre-push hooks pass.
- Checks: headless neovim with this branch's config gives leader `;`, local leader `;`, no mapping on bare `;` or Space, and `;bd` deletes the buffer. On this Mac, `hidutil` shows Caps Lock → F13 on the built-in keyboard, and the LaunchAgent is loaded.

## Review

- Round 1: 2 Important, 3 Nit. Linux loss fixed by the SteamOS remap (plan updated and accepted 2026-12-18); the `; ` guard test added; local leader moved; `isolated_git` nit dismissed (repository convention); `STOW` comment fixed.
- Round 2: 2 Nit, both fixed (hwdb rebuild on every run; test `PATH` isolation).
- Round 3: no findings.

## Limitations

- The herdr-app live check (F13 then `t`; `; t` typed in a terminal) runs after the merge: the live `keys.json` links to the main checkout.
- The SteamOS checks (plan step 21) run after the merge; nothing ran on SteamOS or KDE before this PR.
- The Jomaa was not connected, so Caps Lock on it was not checked live on macOS.
- After the merge: `stow -R keyboard-remap` from `~/Developer/dotfiles`.
