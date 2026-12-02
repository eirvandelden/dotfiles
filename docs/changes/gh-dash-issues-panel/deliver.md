# Delivery account: gh-dash-issues-panel

## Behaviour delivered

- `; i` opens gh-dash as a right split and `; shift-i` as a new tab named "issues", through the new launcher `herdr-app/.local/bin/herdr-app-issues`.
- Inside a clone whose `origin` is on github.com, gh-dash starts on the issues view with "Open issues" first, then "Assigned to me", "My Issues" and "Involved", all limited to the origin repo through `GH_REPO`. An inherited `GH_REPO` is replaced; `upstream` is never used.
- Outside a git repository, without an `origin`, or with an `origin` off github.com, gh-dash opens on the issues view with the stowed issue sections and no repo filter; an inherited `GH_REPO` is cleared.
- Two static layers beside the stowed config: `github/.config/gh-dash/issues.yml` and `issues-fallback.yml`. gh-dash merges each over `config.yml`, so the stowed pager, keybindings and PR sections stay.
- Glossary: **Issues pane** and **Origin repo**.

## Evidence

- Live check through the launcher with a scratch `XDG_CONFIG_HOME` pointing at the worktree layers, in herdr-app terminals read with `hc read`:
  - Dotfiles worktree: tabs `Open issues | Assigned to me | My Issues | Involved`, search `is:issue repo:eirvandelden/dotfiles is:open`; with `GH_REPO=cli/cli` inherited, the same screen. `ctrl+down` scrolled a long preview from 0% to 31%. The PR view showed the stowed PR section titles.
  - Fork (upstream cli/cli, origin eirvandelden/cli): every section searched `repo:eirvandelden/cli`.
  - No remotes (also with `GH_REPO=cli/cli`), a gitlab origin with a GitHub upstream, and `~`: tabs `Assigned to me | My Issues | Involved`, search `is:issue is:open assignee:@me`, no repo filter.

## Check results

- `bin/test`: 127 files, 0 failed (on c6323968). An earlier run on 88dea2f7 failed one timing assertion in `test/start_delivery_test.rb` (10.66 s against 10 s) while a reviewer ran the suite in parallel; that file passed alone and the full rerun was green. This branch does not touch that test.
- `test/herdr_app_issues_test.rb`: 12 tests, 53 assertions.
- shellcheck on the launcher, yamllint on both layers, rubocop on both test files: clean.

## Review outcome

- Round 1 (Claude reviewer): three nits, all fixed: the launcher and test comments now say "every issue section" (`Say the launcher limits the issue sections to origin`), and an https origin with a trailing `/` now resolves (`Accept an https origin with a trailing slash`, regression test first).
- Round 2 (Claude reviewer): no findings. Codex review was not enabled.

## Limitations

- Stowed PR sections that carry `org:` or `user:` still list other repositories in the issues pane, because GitHub ORs owner qualifiers. Agreed in the plan.
- `; i`, `; shift-i` and the shell left after `q` are not checked by key yet: Etienne restows `github` and `herdr-app` (`stow -t "$HOME" github herdr-app`) and reloads herdr-app.
- An SSH host alias for github.com opens the fallback, by design.
