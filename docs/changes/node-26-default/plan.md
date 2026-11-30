# Plan: Node 26 as the default Node version, installed through brew

Author: Etienne van Delden. Status: accepted (2026-11-30). Type: chore. Delivery: autonomous. Codex review: no.

## Problem

`node/.node-version` pins 25.9.0, the global default. Homebrew installs Node 26.13.1, and `~/.nodes/node-26` links to it. Install task 31 still builds Node with `node-build` into `~/.nodes/node-<version>`. With `26` it would build into `~/.nodes/node-26`, which links into brew's keg. Nothing documents that new Nodes come from brew.

## Proposed outcome

A new shell with no project `.node-version` runs Node 26.x from Homebrew. Install task 31 links brew's Node into `~/.nodes/node-<version>` and never builds into the keg. The `dotfiles-maintenance` skill says new Nodes come from brew.

## Affected users and systems

Etienne's shells. The `node` stow package; `~/.node-version` links to it. chnode, via `zsh/.config/zsh/paths.zsh`. `install/utils.sh` and `install/tasks/31_install_default_node.sh`. The `dotfiles-maintenance` skill. Fresh machine installs.

## Constraints

No migration or deploy file changes. Never run stow. Adding the `node` formula to the brew list in `packages.conf` is a new declared dependency (playbook rule 11); Etienne's acceptance of this plan approves it. `node` is already installed on this machine.

## In scope

- `node/.node-version` contains `26`.
- `install_node_runtime` installs through brew: it requires `brew`, runs `brew install node` when the formula is missing, and links `$(brew --prefix node)` to `~/.nodes/node-<version>`.
- `node` joins the brew formula list in `packages.conf`.
- `dotfiles-maintenance` skill states that new Nodes are installed through brew.
- A test for `install_node_runtime`.

## Out of scope

Project `.node-version` files. Older versions in `~/.nodes`. Removing `node-build` from `packages.conf`: it stays for old versions. Any brew uninstall or upgrade. Running stow. Linux install paths beyond keeping the brew-first strategy already in `install/utils.sh`.

## Acceptance criteria

- A fresh shell with no `CHNODE_ROOT` and no project `.node-version` prints `v26.13.1` for `node -v`.
- That shell resolves `which node` to `~/.nodes/node-26/bin/node`.
- Running install task 31 with `26` when `~/.nodes/node-26` already links to brew's Node changes nothing and reports "already installed".
- Running it when `~/.nodes/node-26` is missing creates a link to brew's Node, and never calls `node-build`.
- Running it when `~/.nodes/node-26` is a real directory, a link elsewhere or a dangling link stops with an error and changes nothing.
- Running it when brew has no `node` formula runs `brew install node` first; if that fails, the task stops without linking.
- The `dotfiles-maintenance` skill says new Nodes are installed through brew, not built.

## Decisions

- Autonomous delivery, no Codex review — chosen by Etienne; Codex review not requested.
- Switch install task 31 from `node-build` to brew — chosen by Etienne; `node-build` would build into the brew keg through the `node-26` link.
- Document that new Nodes are installed through brew — requested by Etienne.

## Open questions

None.

## Design

### Domain terms

Not affected: no new terms.

### Diagrams

```mermaid
flowchart LR
  A[node/.node-version = 26] --> B[install_node_runtime]
  B --> C{~/.nodes/node-26 resolves to brew node?}
  C -- yes --> M{major matches brew?}
  M -- yes --> D[log already installed]
  M -- no --> X[die]
  C -- no --> K{path exists?}
  K -- yes --> X
  K -- no --> E[brew install node if missing]
  E --> M2{major matches brew?}
  M2 -- no --> X
  M2 -- yes --> F[ln -s brew prefix to ~/.nodes/node-26]
```

### Signatures

Bash, not Ruby: no RBS. Functions in `install/utils.sh`:

- `node_prefix_for <version>`: unchanged, prints `~/.nodes/node-<version>`.
- `node_is_installed <prefix>`: true only when `<prefix>` is a symlink that resolves to `$(brew --prefix node)` and `<prefix>/bin/node` runs.
- `install_node_runtime [version_file]`: requires `brew`; runs `brew install node` when the formula is missing (only after the link and conflict checks), and dies if that fails; then links the brew prefix to the node prefix; never calls `node-build`.
- Link handling: a missing path gets a new link. A correct link is left alone once its major matches brew's Node; a correct link for another major dies. A link to brew's own prefix that does not run dies with a message that says to run `brew install node` when the formula is missing, or `brew reinstall node` when it is installed. A real directory, a link to anywhere else and a dangling link each make the task die with a message naming the path; it never overwrites, and never links inside a directory or keg.

Not checked: bash project, Steep does not apply.

### Complexity

Not affected: a handful of process calls, run once per install.

### Invariants

- Install never writes into brew's keg. Enforced by linking instead of building. Proof: the test asserts no `node-build` call and that the keg stays untouched.
- An existing correct link is left alone, and a conflicting path is never overwritten. Enforced by `node_is_installed` and the conflict check in `install_node_runtime`.

### Alternatives

- Pin `26.13.1` instead of `26`: rejected, every patch needs a dotfiles commit. `26` follows brew through the link.
- Keep `node-build` for the default: rejected, it collides with the brew link.
- Docs only: rejected by Etienne, task 31 would write into the keg.

## Design decisions

None.

## Integration points

`zsh/.config/zsh/paths.zsh` reads `~/.node-version` through chnode: no change. `install.sh` prints `node/.node-version`: unchanged. `install/tasks/31_install_default_node.sh` calls `install_node_runtime`; its header comment about `node-build` is updated.

## Files that change

- `node/.node-version` — `25.9.0` becomes `26`.
- `install/utils.sh` — `node_is_installed`, `install_node_runtime` use brew.
- `install/tasks/31_install_default_node.sh` — header comment names brew.
- `lefthook-local.yml` — `verify-node-version` accepts a major (`26`) that prefixes the running version (`26.13.1`).
- `packages.conf` — `node` added to the brew formulae.
- `agents/.agents/skills/dotfiles-maintenance/SKILL.md` — one line: new Nodes via brew.
- `test/install_node_runtime_test.rb` — new, with a fake `brew` and a temporary `HOME`.

## Order of work

1. Write the test for the missing-link case, run it, watch it fail.
2. Write the already-installed test.
3. Change `install_node_runtime` and `node_is_installed` until both pass.
4. Change `node/.node-version`, `packages.conf`, the task 31 comment and the skill.
5. Run the lints and `bin/test`, then the Proof checks.

## Risks

chnode matches `26` as a substring of each `~/.nodes` name; the last match wins unless a name matches exactly. A second directory containing `26`, such as `node-26.13.0`, would win by sort order; none exists now. `~/.nodes/node-26` links to Homebrew's unversioned `node`, so a future brew major upgrade (Node 27) silently changes what `26` selects. Accepted: Etienne wants brew to drive updates.

## Proof

- Missing link → `test/install_node_runtime_test.rb` `test_links_brew_node_when_missing`
- Existing link → `test/install_node_runtime_test.rb` `test_leaves_a_correct_link_alone`
- No build into the keg → `test/install_node_runtime_test.rb` `test_never_calls_node_build`
- Formula missing → `test/install_node_runtime_test.rb` `test_installs_formula_before_linking`, `test_stops_when_brew_install_fails`
- Conflicts → `test/install_node_runtime_test.rb` `test_refuses_a_real_directory`, `test_refuses_a_link_elsewhere`, `test_refuses_a_dangling_link`
- Invariant: install never writes into the keg, enforced by linking → `test/install_node_runtime_test.rb` `test_never_calls_node_build`, `test_refuses_a_real_directory`
- The changed file holds `26` → check: `cat node/.node-version` in the worktree.
- A shell that reads that file prints v26.13.1 → check: `cd ~ && env -u CHNODE_ROOT zsh -ic 'chnode 26; node -v; which node'`. `~/.node-version` links to the main checkout, so before the merge this exercises the same chnode argument, not the link.
- Path resolves through the link → same command, `which node` ends in `.nodes/node-26/bin/node`.
- Skill says brew → check: `grep -n brew agents/.agents/skills/dotfiles-maintenance/SKILL.md` shows the Node line.

Per changed file, the unit tests expected, named as behaviour:

- `install/utils.sh`: `install_node_runtime links brew node when missing`, `leaves a correct link alone`, `never calls node-build`, `dies when brew is missing`, `installs the formula before linking`, `stops when brew install fails`, `refuses a real directory, a link elsewhere and a dangling link`, `a conflict does not install the formula`, `refuses a link to brew node for another major`, `names the missing formula for a link to brew's prefix`, `names reinstall for a link to brew's node that does not run`.

Test setup: temporary `HOME`; a fake `brew` script on `PATH` that prints a fake prefix holding a stub `bin/node`; a `node-build` stub that fails the test when called.

---
Domain skills applied: None.

## Critique

### Round 1 (Codex gpt-6.1-sol)

- The Proof check reads the main checkout through `~/.node-version`, so it cannot verify the worktree change → fixed (Proof now checks the worktree file, and runs `chnode 26` directly)
- `node-26` links to unversioned Homebrew `node`, so a future major upgrade can select Node 27 → fixed (documented under Risks as accepted)
- chnode uses substring matching, last match wins, not prefix matching → fixed (Risks corrected; verified in `chnode.sh` `chnode_match`)

### Round 2 (Codex gpt-6.1-sol)

- Version matching cannot prove the prefix links to brew; handling of directories, wrong links and dangling links is undefined → fixed (`node_is_installed` checks the link target; conflicts die without overwriting; tests added)
- Proof omits the formula-install branch → fixed (tests for install-before-link and install failure added)
