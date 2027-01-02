# Review: nix-packages-steamos

## Round 1 — 2026-12-21T13:21Z — 798bbbe2

Passes: Bugs, Security, Compliance, Design (REVIEW.md defaults: the repository has no REVIEW.md). Every test that `## Proof` names exists, and the eight changed test files pass; no test was removed or weakened. shellcheck and rubocop are clean on the changed files. The Deck evidence confirms the `git+file://` originalUrl that `nix_profile_sync` compares against. No Important finding.

- [ ] Nit: `_setup_nix_path` has no Linux guard, so on macOS with Determinate Nix installed (this Mac has `/nix/var/nix/profiles/default/bin`), the editor's PATH puts the Nix bins ahead of Homebrew. This goes against the "macOS keeps working unchanged" constraint; guard it on `uname -s` = Linux, as `nix_profile_on_path` does — `editor/.local/bin/editor:61` → fixed (Keep the Nix profile off the editor PATH on macOS)
- [ ] Nit: the same unguarded `_setup_nix_path` in `editor-wait` — `editor/.local/bin/editor-wait:63` → fixed (Keep the Nix profile off the editor PATH on macOS)
- [ ] Nit: `ensure_nix` leaks the `mktemp` installer file when `curl` or the installer fails, because `set -e` exits before `rm -f`; a `trap` or an `rm` on the failure path fixes it — `install/utils.sh:194` → fixed (Remove the Nix installer staging file when the download or installer fails)
- [ ] Nit: `nix_default_profile` has no `# Usage:` comment, and the plan's `### Signatures` does not list it. The plan says each bash function gets one — `install/utils.sh:164` → fixed (Document nix_default_profile in the plan signatures)

## Round 2 — 2026-12-21T15:44Z — 273579d5

Passes: Bugs, Security, Compliance, Design (REVIEW.md defaults: the repository has no REVIEW.md). The four round 1 fixes hold. The glibc rv change matches the Build departures entry, and `rv shell env bash` exists in rv 0.7.2. Every test that `## Proof` names exists; the eight changed test files pass (`env -u FPATH bin/test`, 8 files, 0 failed). shellcheck at `-S warning` and rubocop are clean on the changed files. No Important finding.

- [ ] Nit: `determine_os` groups plain Arch (`ID=arch`) under `SteamOS`, so on plain Arch task 10 now tells the user to update through the SteamOS updater and runs no update at all, where it ran `pacman -Syu` before. The plan scopes this message to SteamOS only; branch on `OS_DISTRO_ID` (as `nix_installer_planner` does) and keep a pacman hint for plain Arch — `install/tasks/10_update_os.sh:37` → fixed (Name pacman, not the SteamOS updater, when updating plain Arch)
- [ ] Nit: the comment says "a pinned nixpkgs", but the glossary keeps **Pin** for a herdr-app tag, and the plan says `flake.lock` "fixes" a version; write "a fixed nixpkgs" — `test/nix_packages_test.rb:8` → fixed (Say a fixed nixpkgs, not a pinned one, in the package list test)

## Round 3 — 2027-01-02T10:26Z — 17507b4f

Passes: Bugs, Security, Compliance, Design (REVIEW.md defaults: the repository has no REVIEW.md). The branch is rebased on current `origin/main` (with #348 and #349); the `.zshenv` change keeps the new FPATH guard intact. The two round 2 fixes hold. Every test that `## Proof` names exists; the full suite passes (`env -u FPATH bin/test -j 2`, 136 files, 0 failed). shellcheck at `-S warning` and rubocop are clean on the changed files. No Important finding.

- [ ] Nit: `update_os__steamos` checks only `OS_DISTRO_ID == arch`, but `determine_os` also puts every other pacman distro (such as `manjaro` or `endeavouros`, through its pacman fallback) in the `SteamOS` group, so those get the SteamOS updater message; `nix_installer_planner` gives them the `linux` planner. Branch on `steamos|holo` for the updater message, as the planner does, and give every other ID the pacman hint — `install/tasks/10_update_os.sh:39` → fixed (Give every pacman distro but SteamOS the pacman update hint)
- [ ] Nit: the two new tests sit under the `# 6. Missing executables produce a useful error and non-zero exit.` heading, which still labels `test_missing_editor_produces_clear_error` below them; move the heading down to that test, or give the new tests their own numbered heading — `test/editor_test.rb:113` → fixed (Give the Nix profile editor tests their own heading)

## Round 4 — 2027-01-02T10:38Z — 5ec22293

Passes: Bugs, Security, Compliance, Design (REVIEW.md defaults: the repository has no REVIEW.md). The two round 3 fixes hold: `update_os__steamos` gives the SteamOS updater message only to `steamos|holo`, as `nix_installer_planner` does, and every other pacman ID gets the pacman hint; the new `test_other_pacman_distro_update_names_pacman_not_the_steamos_updater` covers the `manjaro` fallback and fails against the round 3 code. The Nix profile editor tests have their own heading. Every test that `## Proof` names exists; the full suite passes (`env -u FPATH bin/test -j 2`, 136 files, 0 failed). shellcheck at `-S warning` and rubocop are clean on the changed files. No finding.
