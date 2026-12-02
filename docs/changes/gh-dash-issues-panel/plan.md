# Plan: gh-dash issues pane in herdr-app

Author: Etienne van Delden de la Haije. Status: accepted (2026-12-02). Type: feature. Delivery: autonomous. Codex review: no.

## Problem

In herdr-app, Etienne cannot see the open issues of the repository he works in without leaving his panes. `; g` opens lazygit beside the focused pane, but no key opens that repository's issues. The earlier idea (slug herdr-issues-mod, a herdr-issues mod) is dropped in favour of gh-dash.

## Proposed outcome

`; i` opens gh-dash as a right split, `; shift-i` as a new tab. gh-dash starts in its issues view. Its first section lists the open issues of the focused pane's repository, and the stowed issue sections follow, limited to that same repository. Outside a GitHub repository the key still opens gh-dash, on the stowed issue sections.

## Affected users and systems

- Etienne, in herdr-app on his machines.
- `herdr-app/.config/herdr-app/keys.json` (two new leader keys).
- A new launcher on PATH, `herdr-app/.local/bin/herdr-app-issues`.
- gh-dash (`gh dash` extension, v4.26.2) and its stowed config, `github/.config/gh-dash/config.yml`, which gh-dash loads under each layer and which this change does not touch.

## Constraints

- Premises read from the repository and the tools:
  - keys.json binds `; g` to `pane.split` (direction right, argv `lazygit`) and `; shift-g` to `tab.new` (name lazygit, argv `lazygit`). `; i` and `; shift-i` are free.
  - herdr-app's `~/.config/herdr-app/AGENTS.md`: new splits and tabs start in the focused terminal's folder; `argv` runs through the login shell launcher, so programs on PATH resolve, and the shell stays open after the program exits. `herdr-app/.local/bin` stows into `~/.local/bin`, which is on PATH.
  - `herdr-app/.config/herdr-app/scripts/open-pr-dash.sh` writes a per-launch config with only `defaults` and `prSections` and runs `gh dash --config <file>`.
  - gh-dash v4.26.2 `ParseConfig` (`internal/config/parser.go`): with `--config <file>`, it loads the global config (`$XDG_CONFIG_HOME/gh-dash/config.yml`, else `~/.config/gh-dash/config.yml`) first, then merges `<file>` over it. Keybindings merge by key; `prSections` and `issuesSections` are replaced wholesale by any layer that defines them. So a `--config` layer keeps the stowed pager and keybindings without an `include:`.
  - gh-dash smart filtering is on by default: launched inside a clone, it adds `repo:<owner/name>` to every section without an explicit `repo:`. It takes the repo from `GH_REPO`, else remote `upstream`, `github`, `origin`, else the first remote. `smartFilteringAtLaunch: false` turns it off. Key `t` toggles it per section.
  - GitHub search ORs owner qualifiers (`repo:`, `org:`, `user:`). Smart filtering's `repo:` on a stowed PR section that holds `org:` or `user:` can still show other repositories.
- The glossary reserves "scope" for the secrets `unlock` loads; this plan says "limited to" instead.
- Tests per the playbook: the launcher gets tests. keys.json and the gh-dash layers are configuration; the launcher test still guards the layers against drift, and `test/herdr_app_keys_test.rb` keeps pinning the leader map.
- Etienne restows (`stow -t "$HOME" github herdr-app`) and reloads herdr-app himself. Agents never run stow.
- Public repository: no work references in new files.
- Permissions: none needed (no dependency, system tool, migration or deploy file).

## In scope

- `; i` (right split) and `; shift-i` (new tab named "issues") in keys.json.
- The launcher `herdr-app-issues`: reads the repo from the `origin` remote; on github.com it opens gh-dash on the repo layer with `GH_REPO` set to origin, replacing any inherited value; otherwise it clears `GH_REPO` and opens the fallback layer.
- Two static gh-dash layers beside `config.yml`, merged over it by gh-dash: `issues.yml` and `issues-fallback.yml`.
- The issues pane keeps the stowed pager, keybindings and PR sections.
- Tests for the launcher and the layers; two leader-map rows.
- Glossary terms: **Issues pane**, **Origin repo**.

## Out of scope

- Changing `github/.config/gh-dash/config.yml` sections, pager or keybindings.
- Rewriting stowed PR sections that hold `org:` or `user:` so that they show only origin.
- Changing open-pr-dash.sh or its config (including its lost keybindings).
- The herdr TUI and Rex: no key there.
- Panes on remote machines; SSH host aliases for github.com (they open the fallback).
- New gh-dash keybindings inside the issues pane.

## Acceptance criteria

- In a pane inside a clone whose `origin` is `git@github.com:eirvandelden/dotfiles.git`, `; i` opens a pane on the right running gh-dash on the issues view. Its first section, "Open issues", lists the open issues of eirvandelden/dotfiles. "Assigned to me", "My Issues" and "Involved" follow, each limited to eirvandelden/dotfiles.
- In that pane, `; shift-i` opens the same gh-dash in a new tab named "issues".
- In a fork whose `upstream` is `other/project` and whose `origin` is `eirvandelden/project`, every issue section shows `eirvandelden/project`.
- In a pane in `~` (no git repository), or in a clone whose `origin` is not on github.com, `; i` opens gh-dash on the issues view with "Assigned to me", "My Issues" and "Involved", not limited to any repository and with no "Open issues" section.
- In the issues pane the stowed keys work: `ctrl+down` pages down, and the PR view shows the stowed PR section titles.
- Quitting gh-dash leaves the pane on a shell in the same folder, as lazygit does.

## Decisions

- Drop the herdr-issues mod entirely; use gh-dash — Etienne wants gh-dash instead.
- `; i` opens gh-dash as a right split, `; shift-i` as a new tab, mirroring `; g` / `; shift-g` — Etienne chose both bindings.
- The issues pane starts in the issues view with a new section on the focused pane's repo (open issues) — Etienne chose repo-focused over assigned-to-me.
- Outside a GitHub repository, `; i` opens plain gh-dash on the stowed issue sections — the key never fails silently.
- The issues pane shows the repo section first, then the stowed issue sections, all limited to the repo — nothing from the stowed view is lost.
- The launcher lives in `herdr-app/.local/bin` — on PATH, so keys.json argv calls it by name and it also runs by hand.
- The repo comes from the `origin` remote, never `upstream` — Etienne only works from origin, never directly on upstream.
- Every section follows origin, through `GH_REPO` — no section disagrees with another.
- PR sections that hold `org:` or `user:` are left to smart filtering and may show other repositories — simplicity wins here; static files and gh-dash's own smart filtering beat a generated config. This narrows the previous decision to sections without owner qualifiers.
- Static layers and a bash launcher, not a generated Ruby config — matches the smart-filtering choice and keeps the design simple.
- The glossary name is **Issues pane**, not issues panel — herdr-app's side panel (`; f`) already owns "panel".
- Delivery: autonomous, Codex review: no — chosen by Etienne; a small change.

## Rejected

- Vendoring jankeesvw/herdr-issues.
- Assigned-to-me filter only, or two sections.
- Upstream (smart filtering's own order) as the repo.
- A generated per-launch config in Ruby with explicit `repo:` filters (see Alternatives).
- A single `Open PRs` section in place of the stowed PR sections.

## Open questions

None.

## Design

### Domain terms

- **Leader** (glossary): the `;` key.
- **PATH stub** (glossary): the test's stand-in `gh`.
- **Issues pane** (new): the gh-dash that `; i` opens as a right split, or `; shift-i` as a tab, through `herdr-app-issues`. It starts on the issues view. Avoid: issues panel.
- **Origin repo** (new): the `owner/name` that the `origin` remote names, only when its URL is on github.com. Avoid: upstream, current repo.
- Repo layer and fallback layer: the two static files `issues.yml` and `issues-fallback.yml`. Plan-local names, not glossary terms.

### Diagrams

```mermaid
sequenceDiagram
  participant K as keys.json (; i / ; shift-i)
  participant L as herdr-app-issues
  participant G as git
  participant D as gh dash
  K->>L: argv in the focused folder
  L->>G: remote get-url origin
  G-->>L: URL or nothing
  alt origin on github.com
    L->>D: exec, GH_REPO=owner/name, --config ~/.config/gh-dash/issues.yml
    D->>D: load config.yml, merge issues.yml, smart-filter every section to GH_REPO
  else no repo, no origin, origin off github.com
    L->>D: exec, GH_REPO unset, --config ~/.config/gh-dash/issues-fallback.yml
    D->>D: load config.yml, merge issues-fallback.yml, smart filtering off
  end
```

```mermaid
classDiagram
  class StowedConfig["config.yml"] {
    prSections 7
    issuesSections 3
    pager
    keybindings
  }
  class RepoLayer["issues.yml"] {
    defaults.view issues
    issuesSections: Open issues + 3 copies
  }
  class FallbackLayer["issues-fallback.yml"] {
    defaults.view issues
    smartFilteringAtLaunch false
  }
  RepoLayer --> StowedConfig : merged over by gh-dash
  FallbackLayer --> StowedConfig : merged over by gh-dash
```

### Signatures

`herdr-app/.local/bin/herdr-app-issues` (new, bash, mode 755, no arguments): opens gh-dash on the issues view for the current folder.

```bash
#!/usr/bin/env bash
set -euo pipefail

config_dir="${XDG_CONFIG_HOME:-$HOME/.config}/gh-dash"
origin=$(git remote get-url origin 2>/dev/null || true)
github='^(git@github\.com:|(ssh|https)://([^@/]+@)?github\.com/)([^/]+/[^/]+)$'

if [[ $origin =~ $github ]]; then
  export GH_REPO="${BASH_REMATCH[4]%.git}"
  exec gh dash --config "$config_dir/issues.yml"
fi
unset GH_REPO
exec gh dash --config "$config_dir/issues-fallback.yml"
```

`github/.config/gh-dash/issues.yml` (new):

```yaml
---
defaults:
  view: issues
issuesSections:
  - title: Open issues
    filters: is:open
  - title: Assigned to me
    filters: is:open assignee:@me
  - title: My Issues
    filters: is:open author:@me
  - title: Involved
    filters: is:open involves:@me -author:@me
```

`github/.config/gh-dash/issues-fallback.yml` (new):

```yaml
---
defaults:
  view: issues
smartFilteringAtLaunch: false
```

keys.json, next to `; g` / `; shift-g`:

- `"; i": {"command": "pane.split", "args": {"direction": "right", "argv": ["herdr-app-issues"]}}`
- `"; shift-i": {"command": "tab.new", "args": {"name": "issues", "argv": ["herdr-app-issues"]}}`

Not checked: no Ruby production code; the launcher is bash, checked by shellcheck.

### Complexity

- Launcher: one local `git remote get-url`, one regex match, one `exec`. No network call, no file written.
- gh-dash: one GitHub search per section of the shown view. Repo layer: 4 issue searches at launch (3 for plain gh-dash). PR view: 7, as today. Fallback: 3.

### Invariants

- The repo layer's issue sections are "Open issues" (`is:open`), then exactly `config.yml`'s `issuesSections`, in order. Enforced by the static `issues.yml`, guarded by a drift test.
- Inside a clone with a github.com origin, `GH_REPO` is origin's `owner/name`, never upstream's and never an inherited value. Enforced by the launcher, which reads only the `origin` remote and exports `GH_REPO` itself.
- The fallback never shows "Open issues" and never filters to a repo, even with a GitHub upstream. Enforced by `issues-fallback.yml` (no `issuesSections`, smart filtering off) and the launcher, which unsets an inherited `GH_REPO`.
- Neither layer defines `include`, `pager`, `keybindings` or `prSections`, so the stowed ones apply. gh-dash's own global-first merge enforces it.
- No filter in `issues.yml` holds `repo:`, so smart filtering adds origin to every issue section.
- `config.yml` stays unchanged; `test/gh_dash_config_test.rb` stays green.

### Alternatives

- **Chosen: static layers, bash launcher.** Fewest moving parts; leans on gh-dash's global-first config merge, smart filtering and `GH_REPO`. Cost: three issue sections (six YAML lines) are repeated in `issues.yml`, guarded by a test; PR sections with `org:`/`user:` may show other repositories.
- **Rejected: generated config in Ruby** (`OriginRepository`, `NoOrigin`, `PanelConfig` under `herdr-app/.local/share/herdr-app-issues/`, writing `~/.cache/herdr-app-issues/<owner>--<name>.yml` with explicit `repo:` filters that replace owner qualifiers). No duplication and every section truly limited to origin, but three classes, three test files and a cache that nothing prunes, for a behaviour Etienne chose to leave to smart filtering.
- **Rejected: the open-pr-dash.sh heredoc pattern.** A per-launch file gains nothing over a static one here: nothing in the layers depends on the launch.

## Design decisions

- Layers live in the `github` package beside `config.yml`, where gh-dash's files belong; the launcher finds them at `${XDG_CONFIG_HOME:-~/.config}/gh-dash`, the folder gh-dash itself reads. `herdr-app/.config/herdr-app/` is not used: `test/herdr_app_package_test.rb` pins that folder's file list.
- The launcher reads `git remote get-url origin`, not `gh repo view`: gh's own resolution can pick upstream and needs the network. `get-url` applies `insteadOf` rewrites.
- `exec` replaces the launcher, so quitting gh-dash returns to herdr-app's login shell, as with lazygit.
- Tab name "issues", lowercase, following "lazygit".
- shellcheck's lefthook glob (`*.{sh,bash}`) misses the extensionless launcher, so `implement` runs `shellcheck -x -S warning` on it by hand.

## Integration points

- herdr-app key handling (`pane.split`, `tab.new` with `argv`).
- gh-dash v4.26.2: `--config` (merged over the global config), `defaults.view`, `smartFilteringAtLaunch`, `GH_REPO`.
- git (`remote get-url`).
- Stow: `github` and `herdr-app` packages.

## Files that change

- `herdr-app/.local/bin/herdr-app-issues` — new launcher.
- `github/.config/gh-dash/issues.yml` — new repo layer.
- `github/.config/gh-dash/issues-fallback.yml` — new fallback layer.
- `herdr-app/.config/herdr-app/keys.json` — `; i` and `; shift-i`.
- `test/herdr_app_issues_test.rb` — new launcher and layer tests.
- `test/herdr_app_keys_test.rb` — two `LEADER_MAP` rows.
- `GLOSSARY.md` — **Issues pane**, **Origin repo** (own commit).

## Order of work

1. Write `test_limits_the_pane_to_an_ssh_origin`, run it, watch it fail (no launcher).
2. Add `herdr-app-issues`; make the launcher tests pass one by one (`ssh://`, https, fork, inherited `GH_REPO`, outside a repository, no origin, off-GitHub origin with a GitHub upstream).
3. Write the layer tests; add `issues.yml` and `issues-fallback.yml`; make them pass.
4. Add the keys.json bindings and the two `LEADER_MAP` rows; run `bin/test test/herdr_app_keys_test.rb test/herdr_app_package_test.rb test/gh_dash_config_test.rb`.
5. Lint: `shellcheck -x -S warning herdr-app/.local/bin/herdr-app-issues`, `yamllint` on both layers, `rubocop` on the test files. Then the full `bin/test`.
6. Live check through the launcher, from the worktree, without restowing: `XDG_CONFIG_HOME` is a scratch folder with `gh-dash` linked to `<worktree>/github/.config/gh-dash` and `gh` linked to `~/.config/gh` (so gh keeps its login). Run `<worktree>/herdr-app/.local/bin/herdr-app-issues` in a terminal (a herdr-app sandbox or `hc run`) and read the screen with `hc read`, in each case: the dotfiles worktree (origin `git@github.com:eirvandelden/dotfiles.git`); a scratch fork clone (upstream on another github.com owner, origin `eirvandelden/<name>`); a scratch `git init` with no origin; a scratch repo with origin off github.com and a GitHub upstream; and `~`. In the first case also press `ctrl+down` and switch to the PR view. Record each case with `delivery-evidence record --kind check`.
7. Etienne restows `github` and `herdr-app`, reloads herdr-app, and tries `; i` and `; shift-i`.

## Risks

- `GH_REPO` and `smartFilteringAtLaunch` behaviour is from the docs and source; the live check (step 6) confirms both before delivery.
- The global-first merge is read from the v4.26.2 source; a gh-dash release that changes it would drop the stowed pager and keybindings from the pane. The live `ctrl+down` check catches it.
- `GH_REPO` also reaches `gh` calls in the stowed keybindings (`merge-pr.sh`, Octo); both pass the repo explicitly, so nothing changes for them.
- An SSH host alias for github.com opens the fallback, by design.
- The launcher runs the `gh` binary, not an interactive-shell alias (such as a 1Password plugin wrapper); gh-dash relies on gh's own stored login, as plain `gh dash` does today.
- A drift between `config.yml` and `issues.yml` issue sections fails the drift test, not the live pane.

## Proof

- `; i` in a dotfiles clone opens "Open issues" plus the three stowed sections, limited to eirvandelden/dotfiles → `test/herdr_app_issues_test.rb` `test_limits_the_pane_to_an_ssh_origin`, `test_limits_the_pane_to_an_https_origin`, `test_the_repo_layer_lists_open_issues_then_the_stowed_issue_sections`; live check step 6.
- `; shift-i` opens the same in a tab named "issues" → check: keys.json entry pinned by `test/herdr_app_keys_test.rb` `LEADER_MAP`; manual `; shift-i` after restow.
- A fork follows origin, not upstream, whatever `GH_REPO` the shell already holds → `test/herdr_app_issues_test.rb` `test_follows_origin_over_upstream_in_a_fork`, `test_origin_replaces_an_inherited_gh_repo`; live check step 6.
- Outside a repository, or with an origin off github.com, the stowed issue sections open unfiltered → `test/herdr_app_issues_test.rb` `test_falls_back_outside_a_repository`, `test_falls_back_without_an_origin_remote`, `test_falls_back_when_origin_is_off_github` (with a GitHub upstream), `test_the_fallback_clears_an_inherited_gh_repo`, `test_the_fallback_layer_lists_the_stowed_issue_sections_unfiltered`; live check step 6.
- The stowed keys and PR sections carry through → `test/herdr_app_issues_test.rb` `test_both_layers_leave_the_pager_keybindings_and_pr_sections_to_the_stowed_config`; live `ctrl+down` in step 6.
- Quitting gh-dash leaves a shell → check: manual `q` in the pane after restow (`exec` plus herdr-app's login-shell launcher).
- Invariant: no filter in `issues.yml` holds `repo:`, enforced by the static file → `test/herdr_app_issues_test.rb` `test_the_repo_layer_leaves_every_issue_section_to_smart_filtering`.

Per changed file, the unit tests expected:

- `herdr-app/.local/bin/herdr-app-issues`: `test_limits_the_pane_to_an_ssh_origin` (`git@github.com:` and `ssh://git@github.com/` forms), `test_limits_the_pane_to_an_https_origin` (with and without `.git`), `test_follows_origin_over_upstream_in_a_fork`, `test_origin_replaces_an_inherited_gh_repo`, `test_falls_back_outside_a_repository`, `test_falls_back_without_an_origin_remote`, `test_falls_back_when_origin_is_off_github`, `test_the_fallback_clears_an_inherited_gh_repo`.
- `github/.config/gh-dash/issues.yml`: `test_the_repo_layer_lists_open_issues_then_the_stowed_issue_sections`, `test_the_repo_layer_leaves_every_issue_section_to_smart_filtering`.
- `github/.config/gh-dash/issues-fallback.yml`: `test_the_fallback_layer_lists_the_stowed_issue_sections_unfiltered`.
- Both layers: `test_both_layers_leave_the_pager_keybindings_and_pr_sections_to_the_stowed_config`.

Test setup: a `sh` PATH stub `gh` logs `GH_REPO` (or `unset`) and its argv to a file. `XDG_CONFIG_HOME` is a temp folder whose `gh-dash` links to the repository's `github/.config/gh-dash`, as stow would. Each repository is a temp `git init` plus `git remote add`, under `IsolatedGit`. `GH_REPO` is unset unless a test sets an inherited value. No DeliveryHarness or HerdrAppHarness.

---
Domain skills applied: software-design, glossary, diagrams, dotfiles-maintenance.

## Critique

### Round 1 (Codex gpt-6.1-sol, medium)

- The premise that a `--config` file loses the stowed pager and keybindings is false: v4.26.2 `ParseConfig` loads the global config first and merges `--config` over it → fixed (premise corrected after reading `internal/config/parser.go` at v4.26.2; `include:` dropped from both layers; the older-version risk replaced by a merge-rule risk; the layer test renamed to `test_both_layers_leave_the_pager_keybindings_and_pr_sections_to_the_stowed_config`)
- The fallback keeps an inherited `GH_REPO`, which contradicts the invariant that the fallback carries none → fixed (the launcher unsets `GH_REPO` before the fallback; tests `test_origin_replaces_an_inherited_gh_repo` and `test_the_fallback_clears_an_inherited_gh_repo` added)
- Step 6 bypasses the launcher, so it cannot verify origin selection or the fallback with a GitHub upstream → fixed (step 6 runs the launcher with a scratch `XDG_CONFIG_HOME` in five cases: dotfiles origin, fork, no origin, off-GitHub origin with a GitHub upstream, and `~`; the launcher reads `${XDG_CONFIG_HOME:-$HOME/.config}`; unit tests cover both SSH forms and a missing origin)
