# Plan: Nix packages on SteamOS and Debian

Author: Etienne van Delden de la Haije. Status: accepted (2026-12-21). Type: feature. Delivery: autonomous. Codex: no.

## Problem

Etienne's setup on the Steam Deck breaks after SteamOS updates. The installer writes packages into SteamOS's root partition: `STEAMOS_PREREQ_PACKAGES` and `STEAMOS_DEV_LIBS` through pacman after `steamos-readonly disable` (`install/utils.sh:175`), yay itself (`install/utils.sh:316`), and the `AUR` list (1password, ghostty, neovide, zed). Each SteamOS A/B update replaces the root partition, so all of those disappear. Linuxbrew in `/home/linuxbrew` survives, but its source builds lose the compiler and headers that pacman supplied. The brainstorm found the cause in the repository.

A read-only probe of the Deck (`deck@dev-steamdeck.home.arpa`, 2026-12-21) confirms it: SteamOS 3.9.8, x86_64, glibc 2.43; pacman no longer has `base-devel` or `gcc`; no yay; `pacman -Qm` is empty; Linuxbrew holds rg, nvim, rv, op, node-build, gcc-15 and more. Determinate Nix 3.21.1 (Nix 2.34.7) is already installed with the `steam-deck` planner (June 2026): `/nix` is a mount of `/home/.steamos/offload/nix`, `nix-daemon.socket` is active, `/etc` is a persistent overlay, and the user profile holds only `nixGLDefault`. The login shell is `/bin/bash`; the Konsole profile "Larger font" starts `/home/linuxbrew/.linuxbrew/bin/zsh`; SteamOS ships `/usr/bin/zsh` and lists it in `/etc/shells`. The 1Password Flatpak 8.12.50 is installed system-wide. rv has only ruby-4.0.2 (the default is 4.0.10). `~/.nodes` holds node-build builds of Node 24.

Two shell gaps add to it. `zsh/.config/zsh/paths.zsh` finds Homebrew only at `/opt/homebrew` or `/usr/local`, and `environment.zsh:46` and `plugins.zsh:14` call `/opt/homebrew/...` paths unconditionally, so on Linux the shell depends on files outside the repository. The Nix daemon script is sourced only in `environment.zsh` (interactive shells), so agent shells that read only `paths.zsh` would not see Nix packages.

## Proposed outcome

On SteamOS and Debian, every package the installer manages comes from Nix, the package manager (not NixOS). The packages live in `/nix`, which on the Deck is a mount of `/home/nix`, so a SteamOS update leaves them intact. Nothing the installer does on Linux writes to the root partition. One `flake.nix` and its `flake.lock` in the repository fix every Linux package version; updating is `nix flake update`, a commit, then `nix profile upgrade` on each machine. Every shell, interactive or not, finds the Nix tools. macOS stays on Homebrew, unchanged.

## Affected users and systems

- Etienne on the Steam Deck (SteamOS) and on any Debian-based machine.
- `install.sh`, `install/utils.sh`, `install/tasks/*`, `packages.conf`, a new `flake.nix` and `flake.lock`, the zsh startup files under `zsh/`.
- Agent shells (Claude, Codex, herdr-app panes) on Linux, through `paths.zsh`.
- `editor/.local/bin/editor` and `editor-wait`, which find nvim through Linuxbrew today.
- Not affected: macOS installs, dotfiles-work, and the config of every stow package except `zsh` and `editor`.

## Constraints

- macOS keeps working unchanged: `install.sh` and `packages.conf` are shared, so the macOS Homebrew path, `BREW`, `BREW_MACOS` and `BREW_TAPS` stay as they are.
- dotfiles-work (`~/Developer/dotfiles-work`) is not touched.
- rv is the only Ruby version manager (playbook rule 8); every Ruby comes from rv, none from Nix.
- GNU stow stays for all config; `50_stow_all.sh` does not change.
- Nix 2.34 names the command `nix profile add` (formerly `nix profile install`).
- Approved now (no stop-and-ask later): the Nix install on Linux through the Determinate installer (rule 8); the Linux flake package list below (rule 11); the Linux removals from `packages.conf` (rule 11); the 1Password Flatpak `com.onepassword.OnePassword` if the integration check passes (rule 11).
- `zsh-autosuggestions` in the Linux set was not named in the approval question; Etienne's "accepted" on this plan approves it (rule 11): `plugins.zsh` loads it on every shell, and today it comes from Homebrew outside `packages.conf`.
- Approved now: Claude writes in user space on the Deck over ssh (no sudo) to run the Proof steps, from the branch checked out in the Deck's `~/Developer/dotfiles`.
- Still needs Etienne: every command that removes Linuxbrew, yay or pacman packages from the Deck (he runs them himself); `chsh -s /usr/bin/zsh` on the Deck; each sudo prompt on the Deck.
- No migrations, no deploy files, no `.github/` changes.
- Markdown: one line per paragraph.

## In scope

- A package list, `nix/packages.json`, that the flake and the tests both read: the shared set (each `BREW` name mapped to its nixpkgs attribute), the Linux set, the brew-only names with a reason each, and the unfree names. A test keeps `BREW` and the package list in step.
- A `flake.nix` at the repository root with one Linux package environment (x86_64-linux and aarch64-linux) holding: git, curl, wget, stow, fzf, ripgrep, shellcheck, yamllint, jq, neovim, bat, glow, delta, gh, mermaid-cli, timg, fd, lazygit, yazi, lua-language-server, shfmt, stylua, htop, unzip, zip, uv, codex, claude-code, _1password-cli, noti, direnv, nix-direnv, zsh-autosuggestions, nodejs_26, gcc, gnumake, pkg-config, and rv.
- An rv derivation in the flake that fetches rv's Linux release binary by sha256.
- `flake.lock` committed.
- The Linux prerequisites task installs Nix with the Determinate installer when `/nix` is missing (`install steam-deck` on SteamOS, the default Linux planner on Debian), and checks that the Nix daemon runs.
- One install task that adds the flake's package environment to the user's Nix profile, or upgrades it when it is already there.
- On Linux, the brew task installs nothing. The AUR and APT tasks, and their functions in `install/utils.sh`, are deleted; the Flatpak task stays.
- The install task refuses to add or upgrade the package environment when the profile element came from another checkout (such as a removed worktree), or when `flake.nix` or `flake.lock` is not tracked by git.
- `install/tasks/10_update_os.sh` on SteamOS tells Etienne to update through the SteamOS updater and runs no pacman; `with_steamos_readonly_disabled` is deleted.
- Node on Linux: `nodejs_26` from the profile is the default; a repository that needs another version gets it from its own devShell through direnv and nix-direnv. chnode and node-build stay macOS-only. Global npm packages install into a prefix under `$HOME`, because the Nix store is read-only.
- Ruby gems with C extensions build with the profile's gcc against rv's rubies.
- `packages.conf`: remove `STEAMOS_PREREQ_PACKAGES`, `STEAMOS_DEV_LIBS`, the `AUR` list (1password, ghostty, neovide, zed), `BREW_LINUX` and the empty `APT` list; the Neovide Flatpak stays.
- zsh: `paths.zsh` puts the Nix profile on PATH for every shell on Linux; the rv completions, rv init, zsh-autosuggestions and `NODE_BUILD_DEFINITIONS` lines stop assuming `/opt/homebrew`.
- The 1Password integration check on the Deck, and the 1Password Flatpak when it passes.
- zsh on the Deck: SteamOS ships `/usr/bin/zsh` (probe), so zsh stays out of the Linux flake and `/usr/bin/zsh` is the shell. A manual step for Etienne points the Konsole profile "Larger font" at `/usr/bin/zsh`, and optionally `chsh -s /usr/bin/zsh`.
- The Flatpak task counts an app installed system-wide as installed, so the existing system 1Password and Firefox are not installed a second time.
- When Nix is already installed (as on the Deck), the prerequisites task skips the installer and only checks that `nix-daemon.socket` is active.
- Exact clean-up commands for Etienne, in the PR body: remove Linuxbrew (`/home/linuxbrew`), `~/.nodes`, and the leftover pacman packages if any; switch the Konsole profile; optionally `nix profile remove nixGLDefault`.
- `environment.zsh`: the Homebrew build flags (`CPPFLAGS`, `LDFLAGS`, `OPENSSL_DIR`, `PKG_CONFIG_PATH`) only when `HOMEBREW_PREFIX` is set; `SSH_AUTH_SOCK` gets a Linux branch for the 1Password Flatpak agent socket when it exists; `nix-daemon.sh` is sourced on macOS only.
- Interactive zsh on Linux puts rv's Ruby back ahead of the Nix profile after Determinate's `/etc/zsh/zshrc` hook has run.
- Task 40 puts rv's default Ruby on PATH itself (through `rv shell env`) when `gem` is missing, so a fresh run from bash reaches stow.
- `editor/.local/bin/editor` and `editor-wait` also look in the Nix profile bins.
- On Debian, the prerequisites task stops with "install zsh and curl first" when either is missing.
- The Nix installer planner comes from the os-release ID: `steamos` or `holo` take `steam-deck`, every other Linux takes `linux`.
- A required manual step for Etienne: `chsh -s /usr/bin/zsh` on the Deck, so every agent shell reads `paths.zsh`.
- Comments and docs that name the AUR task, Linuxbrew or `BREW_LINUX`: tasks 25, 26, 30, 42, `agents/.agents/skills/dotfiles-maintenance/references/repository-layout.md`.
- Tests for every new or changed task and shell behaviour; tests of removed tasks go with them.

## Out of scope

- macOS packages: the move of macOS to Nix is a later, separate plan.
- Retiring Ghostty and Zed on macOS, the `ghostty` and `zed` stow packages, and the `@zed-industries/claude-code-acp` and `codex-acp` npm packages: a separate follow-up plan, `retire-ghostty-zed`.
- NixOS, Jovian-NixOS, home-manager, nix-darwin.
- GUI apps from Nix and nixGL.
- Game-development libraries (`STEAMOS_DEV_LIBS`); a project devShell brings them back if needed.
- Work projects and dotfiles-work.
- A scheduled `flake.lock` update GitHub Action.
- Running the clean-up commands on the Deck (Etienne does that).
- Debian on real hardware: Debian is checked by tests only.

## Acceptance criteria

- After a SteamOS update, Etienne opens a terminal and `rg`, `nvim`, `gh`, `rv`, `node`, `claude` and `op` all run, without a rerun of `install.sh`.
- On a Deck with no `/nix`, `install.sh` installs Nix, adds the package environment to the profile, and never runs `steamos-readonly disable` or pacman.
- Running `install.sh` a second time changes nothing and ends without an error.
- After `nix flake update` is committed and pulled, `nix profile upgrade --all` brings every Linux package to the version in `flake.lock`.
- An agent's non-interactive shell (`zsh -c 'command -v rg'`) on the Deck finds `rg` under the Nix profile.
- `gem install debug rbs` succeeds on the Deck, and `ruby -e 'require "debug"; require "rbs"'` loads both.
- In a repository whose devShell asks for Node 22, `node --version` prints v22 after `cd`; elsewhere it prints v26.
- `npm install -g markdownlint-cli` succeeds on the Deck and `markdownlint` runs.
- On macOS, `install.sh` runs the same Homebrew steps as before this change.
- On Debian, the installer takes the Nix path, not brew or apt (proved by tests).
- `op whoami` on the Deck works: through the 1Password Flatpak app when it unlocks `op` (then the Flatpak goes into `FLATPAK`), otherwise after `op signin` with its own session.
- `ssh-add -l` on the Deck lists Etienne's keys through the 1Password agent socket, when the Flatpak app exposes one.

## Decisions

- Use Nix the package manager, not NixOS — Etienne keeps SteamOS and macOS as the operating systems.
- Move packages to Nix on Linux first; macOS is a later plan — the breakage is on SteamOS.
- GNU stow stays for all config — keeps `STOW_SHARED`, dotfiles-work and tool-written folders working.
- Keep rv for all rubies; no rubies from Nix — Etienne needs several exact Ruby versions side by side and `rv run ruby` shebangs.
- Type: feature — a new install path with new tasks and tests.
- Claude verifies on the Deck over ssh, `deck@dev-steamdeck.home.arpa` — Etienne set up key login during the plan, and a read-only probe ran on 2026-12-21.
- Claude may write in user space on the Deck (no sudo) for the Proof steps, from the branch checked out in the Deck's `~/Developer/dotfiles` — the profile element records that path, so it stays valid after merge when the path goes back to main; sudo steps stay with Etienne.
- `chsh -s /usr/bin/zsh` is a required manual step — the agent-shell and npm criteria depend on agents reading `paths.zsh`.
- Package rv in the repo flake: a derivation that fetches rv's Linux release binary by sha256 — one update path for every package.
- Node: "I don't really care how or who switches nodes, as long as I have a working node per repository; do what is default within the Nix community" — `nodejs_26` in the profile as the default, a devShell per repository through direnv and nix-direnv for any other version, no chnode on Linux.
- Drop Ghostty and Zed: "I've fully moved to herdr-app as a terminal" and "I should fully use neovim from the terminal". This plan only leaves them out of the Linux install; macOS, the stow packages and the acp npm packages go in a separate plan, `retire-ghostty-zed` — each change ships and reverts on its own.
- Put Nix gcc, gnumake and pkg-config in the Linux profile — the only compiler route that survives updates; a `gem install debug rbs` plus `require` check on the Deck catches a glibc mismatch before merge.
- Drop `STEAMOS_DEV_LIBS` — nothing in the repository uses them.
- Nix installer: the Determinate installer's `steam-deck` planner — the only installer built for SteamOS's read-only root.
- Linuxbrew, yay and the pacman/AUR packages leave the Deck through exact commands Etienne runs by hand — destructive and one-off, so no installer code (rule 8).
- Move Debian to Nix too — one package manager and one update path (flake.lock) on every Linux machine.
- Debian is checked by tests only — no Debian machine.
- claude-code and codex come from nixpkgs, a few days behind — one update path everywhere.
- 1Password: check first whether the Flatpak app unlocks the `op` CLI; when it does not, `op` (from Nix) signs in with its own session instead of stopping the delivery — no root setup, survives SteamOS updates.
- Proof of "survives an update": tests and Deck checks show nothing writes the root partition; Etienne reports the first real update later — an update replaces only the root.
- Login shell: check the Deck first, then pick — the probe found `/usr/bin/zsh` in SteamOS and `/etc/shells`, so `/usr/bin/zsh` it is and zsh stays out of the flake.
- Delivery: autonomous without Codex — a fresh Claude critiques the plan, Claude alone reviews the code.
- Design: "Agreed: build macOS-ready" — a package list in `nix/packages.json` that maps `BREW` names to nixpkgs attributes, with a drift test, plus the guards against a foreign-checkout profile element and an untracked flake — the macOS plan can adopt the list later without a redesign (the option's stated result; no separate reason given).
- `10_update_os.sh` on SteamOS points to the SteamOS updater and runs no pacman — pacman updates fight the A/B image.

## Open questions

None.

## Design

### Domain terms

New terms, written to `GLOSSARY.md` once the plan is accepted:

- **Package list** — `nix/packages.json`: the one list of Nix packages, read by `flake.nix` and by the tests.
- **Shared set** — the part of the package list that mirrors `BREW`: each Homebrew name mapped to a nixpkgs attribute, such as `"git-delta": "delta"` or `"node": "nodejs_26"`.
- **Linux set** — Nix packages with no `BREW` entry: gcc, gnumake, pkg-config, direnv, nix-direnv, zsh-autosuggestions, noti.
- **Brew-only** — a `BREW` name with a recorded reason to have no Nix package: zsh (SteamOS ships it), chnode and node-build (macOS Node only).
- **Package environment** — the flake output `packages.<system>.dotfiles`: one `buildEnv` of the shared set and the Linux set.
- **Profile element** — one named entry in the user's Nix profile; the package environment is the element `dotfiles`. Avoid: profile package.
- **Root partition** — SteamOS's read-only A/B system partition, which each update replaces.

"Pin" keeps its glossary meaning (a herdr-app tag); `flake.lock` "fixes" a version.

### Diagrams

Before (Linux today):

```mermaid
sequenceDiagram
  participant I as install.sh
  participant P as 15 prereqs
  participant B as 20 brew
  participant A as 21 AUR
  participant D as 22 APT
  I->>P: SteamOS: steamos-readonly disable, pacman -S prereqs + dev libs
  I->>B: Linuxbrew: BREW + BREW_LINUX
  I->>A: yay (built with makepkg), AUR list, root partition
  I->>D: Debian: apt
```

After:

```mermaid
classDiagram
  class PackagesConf { BREW BREW_MACOS FLATPAK }
  class PackageList { shared linux brewOnly unfree }
  class Flake { packages.SYSTEM.dotfiles packages.SYSTEM.rv }
  class RvDerivation { version sources.SYSTEM }
  class Utils { ensure_prereqs_linux() nix_profile_sync() ensure_node_runtime() flatpak_is_installed() }
  class PathsZsh { Linux block: profile bins, npm prefix }
  Flake --> PackageList : reads
  Flake --> RvDerivation : calls
  PackageList ..> PackagesConf : mirrors BREW, drift test
  Utils --> Flake : nix profile add / upgrade
  PathsZsh ..> Flake : puts the profile on PATH
```

```mermaid
stateDiagram-v2
  [*] --> Absent
  Absent --> Current: nix profile add ROOT#dotfiles
  Current --> Current: nix profile upgrade dotfiles
  Current --> Foreign: element came from another checkout
  Foreign --> [*]: task dies, profile unchanged
```

### Signatures

No Ruby production code: the change is bash, Nix and zsh. Each bash function gets a usage comment, as `install/utils.sh` does today.

`nix/packages.json` — the package list:

```json
{ "shared": { "git": "git", "git-delta": "delta", "node": "nodejs_26", "1password-cli": "_1password-cli", "rv": "rv" },
  "linux": ["gcc", "gnumake", "pkg-config", "direnv", "nix-direnv", "zsh-autosuggestions", "noti"],
  "brewOnly": { "zsh": "SteamOS ships /usr/bin/zsh", "chnode": "macOS Node only", "node-build": "macOS Node only" },
  "unfree": ["claude-code", "1password-cli"] }
```

(`shared` lists every `BREW` entry except the brew-only ones; the snippet shows the shape.)

`flake.nix` — Linux packages, fixed by `flake.lock`:

- Input `nixpkgs` = `github:NixOS/nixpkgs/nixpkgs-unstable`. Systems `x86_64-linux`, `aarch64-linux`; the macOS plan adds `aarch64-darwin`.
- nixpkgs imported with `config.allowUnfreePredicate = pkg: elem (getName pkg) list.unfree`.
- `packages.<system>.rv` — `nix/rv.nix`.
- `packages.<system>.dotfiles` — `buildEnv { name = "dotfiles"; paths = map attr (attrValues shared ++ linux); }`, with `rv` resolved from `packages.<system>.rv`.
- `devShells.<system>.default` — not added.

`nix/rv.nix` — `stdenv.mkDerivation` for rv 0.7.2: `fetchurl` of `rv-<arch>-unknown-linux-gnu.tar.xz` from `github.com/spinel-coop/rv/releases`, sha256 per system from the release's `rv-<arch>-unknown-linux-gnu.tar.xz.sha256`; `autoPatchelfHook` patches the dynamic binary, with `stdenv.cc.cc.lib` for libgcc_s; installs every executable in the tarball into `$out/bin`.

`install/utils.sh`:

- `ensure_prereqs_linux` — Usage: `ensure_prereqs_linux`. Runs `ensure_nix`, then `nix_daemon_ready`. Replaces `ensure_prereqs_steamos` and `ensure_prereqs_debian`; `ensure_prereqs` calls it for SteamOS and Debian.
- `nix_installer_planner` — prints `steam-deck` when `OS_DISTRO_ID` is `steamos` or `holo`, else `linux` (plain Arch and Debian).
- `nix_default_profile` — Usage: `nix_default_profile`. Prints `${NIX_DEFAULT_PROFILE:-/nix/var/nix/profiles/default}`.
- `ensure_nix` — returns when `${NIX_DEFAULT_PROFILE:-/nix/var/nix/profiles/default}/bin/nix` exists. Otherwise requires curl (dies "install curl first" when missing), downloads the Determinate installer to a staging file, runs it with `install <planner> --no-confirm`.
- `nix_daemon_ready` — dies unless `systemctl is-active --quiet nix-daemon.socket`, with "Run: sudo systemctl enable --now nix-daemon.socket".
- `nix_profile_on_path` — Linux only, by its own `uname -s` check (it runs before `determine_os`): prepends `~/.nix-profile/bin` and the default profile's bin when they exist. `task_bootstrap` calls it, so every task (each its own process) sees the profile.
- `nix_flake_tracked <root>` — dies unless `git -C <root> ls-files --error-unmatch flake.nix flake.lock nix/packages.json nix/rv.nix` succeeds.
- `nix_profile_element_source <name>` — prints the element's `originalUrl` from `nix profile list --json`, or nothing. Without an element (`grep -q '"dotfiles"'` fails) it needs no JSON parser; with one, it uses the profile's `jq`.
- `nix_profile_sync <root>` — no element: `nix profile add <root>#dotfiles`. Element from `<root>`: `nix profile upgrade dotfiles`. Element from elsewhere: dies and prints both locations and `nix profile remove dotfiles`.
- `npm_global_prefix` — prints `$HOME/.local/share/npm`; task 41 exports it as `NPM_CONFIG_PREFIX` on Linux.
- `ensure_node_runtime <version file>` — macOS: `install_node_runtime` unchanged. Linux: dies unless `node --version` has the file's major, naming `nix/packages.json`.
- `flatpak_is_installed <id>` — true for a `--user` or a `--system` install.
- Deleted: `with_steamos_readonly_disabled`, `steamos_readonly_supported`, `ensure_prereqs_steamos`, `ensure_prereqs_debian`, `ensure_yay_installed`, `aur_is_installed`, `install_aur_packages`, `apt_is_installed`, `install_apt_packages`.

Tasks:

- `15_ensure_prereqs.sh` — comments only.
- `20_install_brew_packages.sh` — on Linux logs "brew: not used on Linux; packages come from Nix" and returns.
- `21_install_nix_packages.sh` (new; replaces the AUR task's slot) — skips on macOS; on Linux runs `nix_daemon_ready`, `nix_flake_tracked`, `nix_profile_sync`.
- `22_install_apt_packages.sh`, `21_install_aur_packages.sh` — deleted.
- `10_update_os.sh` — SteamOS branch prints "Update SteamOS through its own updater" and runs nothing.
- `31_install_default_node.sh` — calls `ensure_node_runtime`.
- `41_install_default_npm_packages.sh` — on Linux exports `NPM_CONFIG_PREFIX="$(npm_global_prefix)"`.
- `install.sh` — the run list, the header comment and the logo's Manager line.

zsh:

- `paths.zsh`, new step 1b, guarded by `[[ $OSTYPE == linux* ]]`: prepend `$HOME/.nix-profile/bin` and `/nix/var/nix/profiles/default/bin` when they exist; export `NPM_CONFIG_PREFIX=$HOME/.local/share/npm` and add its `bin`. Prepends directly; does not source `nix-daemon.sh`. The default-profile path honours `NIX_DEFAULT_PROFILE`, so tests never see a real `/nix`.
- `paths.zsh` step 3: `SSL_CERT_FILE` only when `HOMEBREW_PREFIX` is set.
- `paths.zsh` step 4 and `.zprofile`: rv from `${HOMEBREW_PREFIX}/bin/rv`, else `$HOME/.nix-profile/bin/rv`.
- `environment.zsh:46`: rv completions only when `rv` is on PATH, from PATH.
- `plugins.zsh:14`: source the first readable zsh-autosuggestions file of `/opt/homebrew/share/...` and `$HOME/.nix-profile/share/...`.
- `.zshenv` (ZDOTDIR): `NODE_BUILD_DEFINITIONS` only on macOS.

`packages.conf`: remove `BREW_LINUX`, `STEAMOS_PREREQ_PACKAGES`, `STEAMOS_DEV_LIBS`, `AUR`, `APT`; rewrite the strategy header; add `com.onepassword.OnePassword` to `FLATPAK` only when the 1Password check passes.

Not checked: the change has no Ruby production code; shellcheck, `nix flake check` and the tests cover bash, Nix and zsh.

### Complexity

- Task 21: one `nix profile list --json`, one flake evaluation, one add or upgrade, whatever the number of packages. The first run downloads the closure once; a rerun with an unchanged `flake.lock` downloads nothing.
- Task 15 with Nix present: one file test and one `systemctl` call, no network.
- Shell start on Linux: two folder tests, no subprocess. macOS: one `$OSTYPE` comparison more.

### Invariants

- `BREW` = shared set keys ∪ brew-only keys, and the two do not overlap — enforced by `test/nix_packages_test.rb`.
- No SteamOS install path writes the root partition: nothing under `install/` runs `pacman`, `yay`, `makepkg` or `steamos-readonly` as a command (`need_cmd pacman` probes in `determine_os` do not count; Debian's manual `apt-get dist-upgrade` in task 10 stays) — enforced by deleting those functions; proved by a source scan and by logging stubs in `test/linux_prereqs_test.rb`.
- The profile holds at most one `dotfiles` element, and it comes from this checkout — enforced by `nix_profile_sync`; proved in `test/nix_profile_install_test.rb`.
- Only `claude-code` and `1password-cli` may be unfree — enforced by `allowUnfreePredicate`; proved in `test/nix_packages_test.rb`.
- macOS PATH and macOS install steps are unchanged — enforced by `$OSTYPE`/`OS` guards; proved in `test/zsh_nix_path_test.rb` and the macOS case of `test/nix_profile_install_test.rb`.
- rv stays ahead of every other tool on PATH, after the Nix profile — enforced by the step order in `paths.zsh`; proved in `test/zsh_nix_path_test.rb`.

### Alternatives

- Least change — the same flake and task 21 without the guards, keeping the APT task. Rejected: a profile element added from a worktree breaks `nix profile upgrade` once the worktree is removed, and an APT path contradicts moving Debian to Nix.
- Robust — this design plus `nix_failure_hint`, which maps Nix error text to fixes, a `NIX_ROOT` override and about seven test files. Rejected: the error matching goes stale with Nix releases; raw stderr already names the problem.
- Blend — the least-change base with the two guards, without the package list. Rejected by Etienne in favour of the package list the macOS plan can adopt.

## Design decisions

- Element and output name `dotfiles`, not `dotfiles-linux`: the macOS plan reuses the name.
- rv from the glibc release with `autoPatchelfHook`: rv installs Rubies for the libc it was built for, so the musl build installed musl Rubies that cannot run on SteamOS or Debian (see Build departures).
- `paths.zsh` prepends the profile bins directly instead of sourcing `nix-daemon.sh`: that script's `__ETC_PROFILE_NIX_SOURCED` guard skips child shells whose PATH was reset. `environment.zsh` keeps sourcing it for interactive shells.
- The npm prefix `~/.local/share/npm` is written in `paths.zsh` and in `npm_global_prefix`; a test keeps them equal.
- Debian without curl or zsh: the prerequisites task dies with "install zsh and curl first", since the APT prerequisites are gone.
- gcc, gnumake and pkg-config stay in the one Linux set for Debian too, following "one update path on every Linux machine"; on Debian the Nix gcc does not search `/usr/include`, so a gem that needs an apt `-dev` library builds in a devShell (see Risks).
- Build departures (2026-12-21): `paths.zsh` runs the Homebrew step and the chnode step only on macOS or when `HOMEBREW_PREFIX` is set, so a Linux shell never reads the host's `/opt/homebrew`; the rv lookup is `find_rv_binary` in `paths.zsh`, shared with `.zprofile` and `environment.zsh`; `rv_ruby_on_path` in `install/utils.sh` carries the task 40 change; `test/nix_install_harness.rb` is the shared stub setup of the Linux tests. rv comes from the glibc release, not the static musl one (found on the Deck, 2026-12-21): the musl rv installed musl Rubies (`/lib/ld-musl-x86_64.so.1`), which fail on glibc Linux, and `rv run` reported `NoMatchingRuby`; the derivation uses `autoPatchelfHook` and `stdenv.cc.cc.lib`, and `test_rv_comes_from_the_glibc_release` guards it.
- 1Password result on the Deck (2026-12-21): `op whoami` through the Flatpak app fails with "no account found", and the Flatpak app exposes no agent socket, so `FLATPAK` stays unchanged and `op signin` is the route; the `ssh-add -l` check waits for Etienne.
- No conflict with `## Decisions`.

## Integration points

- Determinate installer (`https://install.determinate.systems/nix`), only when Nix is missing.
- nixpkgs-unstable through `flake.lock`; rv's GitHub releases.
- Flathub, for the 1Password Flatpak.
- The Deck over ssh (`deck@dev-steamdeck.home.arpa`) for the checks.
- herdr-app, gh extension and uv tasks, which now find curl, jq, gh and uv in the profile.

## Files that change

- `nix/packages.json` — new: the package list.
- `nix/rv.nix` — new: rv derivation.
- `flake.nix`, `flake.lock` — new: Linux package environment.
- `packages.conf` — remove the Linux brew, AUR, APT and pacman lists; header text.
- `install/utils.sh` — Nix functions in; pacman, yay, apt, readonly functions out; Flatpak and Node changes.
- `install/tasks/00_common.sh` — `task_bootstrap` calls `nix_profile_on_path`.
- `install/tasks/10_update_os.sh`, `15_ensure_prereqs.sh`, `20_install_brew_packages.sh`, `31_install_default_node.sh`, `41_install_default_npm_packages.sh` — as above.
- `install/tasks/21_install_nix_packages.sh` — new.
- `install/tasks/21_install_aur_packages.sh`, `22_install_apt_packages.sh` — deleted.
- `install.sh` — run list and text.
- `zsh/.config/zsh/paths.zsh`, `.zprofile`, `.zshenv`, `environment.zsh`, `plugins.zsh` — Linux Nix block, no `/opt/homebrew` hard-wiring.
- `agents/.agents/skills/dotfiles-maintenance/SKILL.md`, `README.md` — where they name yay, Linuxbrew or AUR.
- `GLOSSARY.md` — the new terms, after acceptance.
- `editor/.local/bin/editor`, `editor/.local/bin/editor-wait` — Nix profile bins in the nvim search.
- `zsh/.config/zsh/.zshrc` or `environment.zsh` — rv ahead of the Nix profile after `/etc/zsh/zshrc`.
- `install/tasks/40_install_default_ruby_gems.sh` — rv's default Ruby on PATH when `gem` is missing.
- `install/tasks/25_install_gh_extensions.sh`, `26_install_herdr_app.sh`, `30_install_default_ruby.sh`, `42_install_uv_tools.sh` — comments.
- `agents/.agents/skills/dotfiles-maintenance/references/repository-layout.md` — the list names.
- Tests: `test/editor_test.rb` (new case), `test/nix_packages_test.rb`, `test/nix_profile_install_test.rb`, `test/linux_prereqs_test.rb`, `test/zsh_nix_path_test.rb`, `test/flatpak_install_test.rb` (new); `test/install_node_runtime_test.rb` (new cases).

## Order of work

1. Write `test/nix_profile_install_test.rb` "a Linux machine without the element gets it added" (nix stub, os-release fixture), run it, watch it fail.
2. Write `nix/packages.json`, `nix/rv.nix`, `flake.nix`; `git add` them (a flake sees only tracked files); run `nix flake lock` and `nix eval .#packages.x86_64-linux.dotfiles.name`; add `test/nix_packages_test.rb`.
3. Add the Nix functions to `install/utils.sh`, `00_common.sh`, and task 21; make step 1 pass; add the rerun, foreign-source, untracked and macOS cases.
4. Task 15 and `ensure_prereqs_linux`; `test/linux_prereqs_test.rb` with the root-partition scan.
5. Delete the AUR and APT tasks and functions; task 10; task 20; `install.sh`; `packages.conf`.
6. Node and npm: `ensure_node_runtime`, task 31, task 41; new cases in `test/install_node_runtime_test.rb`.
7. Flatpak: `flatpak_is_installed`; `test/flatpak_install_test.rb`.
8. zsh files; `test/zsh_nix_path_test.rb`.
9. Docs: dotfiles-maintenance skill, README.
10. Full suite, linters, `nix eval` of the package names on the Mac (recorded with `delivery-evidence`), then the Deck checks over ssh (Proof list): push the branch, check it out in the Deck's `~/Developer/dotfiles`, run the steps in user space, record each with `delivery-evidence`. Etienne runs `chsh` and any sudo step when asked.
11. 1Password check on the Deck: `op whoami` through the Flatpak app. Pass: add the Flatpak to `FLATPAK`. Fail: record it, leave `FLATPAK` unchanged, and check `op signin` instead.
12. After the delivery: the PR body lists Etienne's clean-up commands and says to return the Deck's `~/Developer/dotfiles` to main after merge.

## Risks

- glibc: gems built with Nix gcc against rv's rubies can fail to load if Nix's glibc is newer than the Deck's 2.43. The `gem install debug rbs` check catches it; the fallback is a stop-and-ask.
- The element name and `originalUrl` format in Nix 2.34 (`git+file://` for a git checkout) need a check on the Deck before `nix_profile_sync`'s comparison is final.
- `buildEnv` collisions between gcc, binutils and other packages; checked by evaluating and building on the Deck.
- `nix profile upgrade` re-reads the checkout: a dirty working tree goes into the profile.
- nix-direnv: `environment.zsh` sources its direnvrc into zsh, but direnv reads it from `~/.config/direnv/direnvrc`. Built-in `use flake` still meets the Node criterion, only slower; a fix is a separate change.
- A repository with only a `.node-version` and no devShell gets Node 26 on Linux.
- The Konsole profile and the Linuxbrew removal are Etienne's manual steps; until he switches the Konsole profile, removing Linuxbrew breaks that terminal.
- claude-code and codex lag nixpkgs by a few days.
- CI runs on ubuntu without Nix, and `.github/` stays unchanged: the Nix invariants (unfree, package names, rv hashes) are text checks in CI; a local `nix eval` and the Deck build prove them for real. On ubuntu CI the new Linux block in `paths.zsh` runs inside the existing zsh path tests, so it must be a no-op without `/nix`.
- Debian: the Nix gcc does not search `/usr/include` or `/usr/lib`; gems that need apt `-dev` libraries build in a devShell.
- 1Password: the Flatpak app most likely cannot unlock `op`; `op signin` sessions expire and ask for the account password.
- The `nixGLDefault` element stays in the profile until Etienne removes it.

## Proof

- After a SteamOS update, tools still run → check: on the Deck, `for t in rg nvim gh rv node claude op; do command -v $t; done` resolves every tool under `/home/deck/.nix-profile` or `/nix`; plus `test/linux_prereqs_test.rb` `test_no_linux_task_writes_the_root_partition`. Etienne reports the first real update later.
- Fresh Deck installs Nix and the environment, never pacman → `test/linux_prereqs_test.rb` `test_steamos_without_nix_runs_the_steam_deck_planner`, `test_no_linux_task_writes_the_root_partition`; `test/nix_profile_install_test.rb` `test_linux_machine_without_the_element_gets_it_added`.
- Second run changes nothing → `test/nix_profile_install_test.rb` `test_second_run_upgrades_and_adds_nothing`; check: run `install.sh` twice on the Deck, the second ends with exit 0 and `nix profile history` shows no new generation.
- `nix flake update` then upgrade moves every package → check: on the Deck, after a local `nix flake update`, `nix profile upgrade --all` and `nix profile list` shows the new store path.
- Login shell is zsh → check: `ssh deck@dev-steamdeck.home.arpa getent passwd deck` ends in `/usr/bin/zsh`.
- Interactive zsh keeps rv ahead → `test/zsh_nix_path_test.rb` `test_interactive_linux_shell_keeps_rv_ahead_after_the_nix_hook`.
- Fresh run from bash reaches stow → `test/linux_prereqs_test.rb` `test_gem_task_finds_rv_ruby_without_a_zsh_parent`.
- `ssh-add -l` lists keys → check: on the Deck, `ssh-add -l` in a new zsh.
- Agent shell finds `rg` → `test/zsh_nix_path_test.rb` `test_linux_non_interactive_zsh_finds_profile_tools`; check: `ssh deck@dev-steamdeck.home.arpa zsh -c 'command -v rg'`.
- Native gems build and load → check: on the Deck, `gem install debug rbs && ruby -e 'require "debug"; require "rbs"'`.
- Node per repository → check: on the Deck, a scratch folder with a `flake.nix` devShell of `nodejs_22` and `.envrc` `use flake` prints v22 after `cd`; outside it prints v26.
- `npm install -g` works → `test/install_node_runtime_test.rb` `test_linux_npm_prefix_is_under_home`; check: on the Deck, `npm install -g markdownlint-cli && markdownlint --version`.
- macOS unchanged → `test/nix_profile_install_test.rb` `test_macos_skips_the_task`; `test/zsh_nix_path_test.rb` `test_macos_path_gains_no_nix_entry`; `test/linux_prereqs_test.rb` `test_macos_brew_task_still_installs_brew_lists`.
- Debian takes the Nix path → `test/linux_prereqs_test.rb` `test_debian_without_nix_runs_the_linux_planner`, `test/nix_profile_install_test.rb` `test_debian_takes_the_nix_path`.
- 1Password route decided on evidence → check: on the Deck, `op whoami` with the Flatpak app unlocked; result recorded with `delivery-evidence`.
- Invariant: `BREW` equals shared ∪ brew-only, enforced by the package list → `test/nix_packages_test.rb` `test_every_brew_name_has_a_nix_package_or_a_reason`, `test_shared_set_holds_nothing_brew_lacks`.
- Invariant: only two unfree packages, enforced by `allowUnfreePredicate` → `test/nix_packages_test.rb` `test_only_claude_code_and_1password_cli_are_unfree`.
- Invariant: one element from this checkout, enforced by `nix_profile_sync` → `test/nix_profile_install_test.rb` `test_element_from_another_checkout_stops_the_task`.
- Invariant: rv ahead on PATH, enforced by `paths.zsh` order → `test/zsh_nix_path_test.rb` `test_rv_stays_ahead_of_the_profile`.

Per changed file, the unit tests expected:

- `install/utils.sh`: `ensure_nix skips when nix exists`, `ensure_nix dies without curl`, `nix_daemon_ready names the systemctl fix`, `nix_profile_sync adds / upgrades / refuses a foreign element`, `nix_flake_tracked refuses an untracked flake`, `flatpak_is_installed counts a system install`, `ensure_node_runtime refuses a wrong major on Linux and never calls brew`.
- `install/tasks/21_install_nix_packages.sh`: skips on macOS; adds; upgrades.
- `install/tasks/10_update_os.sh`: SteamOS runs no pacman.
- `install/tasks/20_install_brew_packages.sh`: Linux calls no brew.
- `nix/packages.json` + `flake.nix`: drift, unfree, `flake.lock` fixes nixpkgs, an rv sha256 per Linux system, no zsh.
- `zsh/.config/zsh/paths.zsh` and friends: Linux finds profile tools; npm prefix matches `npm_global_prefix`; no Homebrew `SSL_CERT_FILE` on Linux; autosuggestions from the profile; macOS unchanged.

Test setup: PATH stubs for `nix`, `systemctl`, `curl`, `git`, `flatpak`, `brew`, `pacman`, `steamos-readonly`, `yay`, `apt-get` that log their arguments; `OS_RELEASE_FILE` fixtures for SteamOS and Debian; a scratch `HOME`; `NIX_DEFAULT_PROFILE` pointing into it; a `uname` stub, as `test/herdr_app_install_test.rb` and `test/keyboard_remap_linux_test.rb` do, so the Linux branch runs on the Mac; zsh tests run `zsh -f -c` and assign `OSTYPE` inside the script (zsh ignores it from the environment), with `NIX_DEFAULT_PROFILE` and `HOME` in a scratch folder; the existing zsh path tests run once more with `OSTYPE=linux-gnu`.

---
Domain skills applied: software-design, glossary.

## Critique

### Round 1 (claude)

- `op` from the Nix store cannot carry setgid, and 1Password does not support `op` integration with its Flatpak app, so the check would stop on a known result; `SSH_AUTH_SOCK` is the macOS path on every OS → fixed (Etienne chose: keep the check, fall back to `op signin` sessions; Linux `SSH_AUTH_SOCK` branch added to In scope, criteria and Proof)
- The Proof steps write on the Deck while the Decision allowed only read-only checks, and the Deck checkout for verification was unnamed → fixed (Etienne approved user-space writes from the branch checked out in the Deck's `~/Developer/dotfiles`; Decisions, Constraints and Order of work step 10 updated)
- Agent shells start `$SHELL`, which is `/bin/bash`, so they never read `paths.zsh` → fixed (Etienne made `chsh -s /usr/bin/zsh` a required manual step; Proof check on `getent passwd deck`)
- On a fresh run from bash, task 40 finds no `gem` and the installer never reaches stow → fixed (task 40 puts rv's default Ruby on PATH itself; test `test_gem_task_finds_rv_ruby_without_a_zsh_parent`)
- `nix_profile_element_source` needs a JSON parser before jq exists → fixed (no element is decided with grep; jq is used only once the element provides it)
- Debian ships no zsh, and Nix gcc shadows the system compiler there → fixed (prerequisites stop with "install zsh and curl first"; the Debian gcc trade-off recorded in Design decisions and Risks)
- The planner would run `steam-deck` on plain Arch → fixed (planner from `OS_DISTRO_ID`: `steamos` or `holo` only)
- The source scan would fail on `need_cmd` probes and on Debian's manual update → fixed (invariant scoped to commands that write SteamOS's root partition)
- The test setup cannot reach the Linux branch on the Mac, zsh ignores `OSTYPE` from the environment, and CI is ubuntu → fixed (`uname` stub, `OSTYPE` assigned inside the script, `NIX_DEFAULT_PROFILE` override in `paths.zsh`, existing zsh tests rerun with Linux `OSTYPE`, `nix_profile_on_path` checks `uname -s`)
- CI runs no Nix, and `nix flake lock` runs before the new files are tracked → fixed (test levels stated in Risks; local `nix eval` recorded as evidence; `git add` before `nix flake lock` in step 2)
- Interactive shells reorder PATH after Determinate's zsh hook, and `environment.zsh` exports Homebrew build flags on Linux → fixed (rv re-applied after the hook, build flags guarded on `HOMEBREW_PREFIX`, `nix-daemon.sh` sourced on macOS only, interactive-order test added)
- `editor`, `editor-wait`, a dotfiles-maintenance reference and task comments still name Linuxbrew, AUR or the brew task → fixed (added to In scope and Files that change, with an `editor_test.rb` case)
- The `buildEnv` sketch has a precedence bug → fixed (the `map` now covers the shared set and the Linux set together)
- The plan contradicts itself on the probe and on "every stow package's config" → fixed (Decision and Affected lines rewritten)
