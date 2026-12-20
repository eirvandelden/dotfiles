#!/usr/bin/env ruby
require "minitest/autorun"
require "fileutils"
require "json"
require "open3"
require "tmpdir"
require_relative "../claude/.claude/hooks/remote_matcher"
require_relative "git_fixture"
require_relative "isolated_git"

# The consent guard is a Claude Code PreToolUse hook. It reads the tool call as
# JSON on stdin and exits 2 (block, reason on stderr) when the command needs
# consent the user has not given, 0 when the command may run.
#
# It guards only what nothing else can: flags and commands that act outside this
# machine. Keeping commits and pushes off main is not its job — lefthook refuses
# them locally, and the "protect main" ruleset refuses them on GitHub, neither of
# which has to work out what a shell command means.
class ConsentGuardTest < Minitest::Test
  GUARD = File.expand_path("../claude/.claude/hooks/consent-guard.rb", __dir__)

  OWNER = "eirvandelden".freeze

  REPOSITORY = GitFixture.new do |repo|
    system("git", "init", "--quiet", "--initial-branch=main", repo, exception: true)
    system("git", "-C", repo, "remote", "add", "origin", "git@github.com:#{OWNER}/dotfiles.git", exception: true)
  end

  def setup
    @repo = self.class::REPOSITORY.copy
    # A home of its own, so the guard reads the allowlist this test wrote and
    # never the one installed on the machine running the suite.
    @home = Dir.mktmpdir
    FileUtils.mkdir_p(File.join(@home, ".claude"))
  end

  def teardown
    FileUtils.rm_rf(@repo)
    FileUtils.rm_rf(@home)
  end

  def test_unrelated_commands_run_untouched
    stdout, stderr, status = run_guard("ls -la")

    assert_equal(0, status.exitstatus, stderr)
    assert_empty(stdout)
  end

  # Not this hook's job. lefthook's pre-commit refuses it, and the GitHub ruleset
  # refuses the push. Asserted so the boundary is deliberate rather than forgotten.
  def test_committing_on_main_is_left_to_lefthook_and_the_ruleset
    _, stderr, status = run_guard("git commit -m 'quick fix'")

    assert_equal(0, status.exitstatus, stderr)
  end

  def test_pushing_to_main_is_left_to_the_ruleset
    _, stderr, status = run_guard("git push origin main")

    assert_equal(0, status.exitstatus, stderr)
  end

  def test_plain_force_push_is_blocked_with_force_with_lease_advice
    _, stderr, status = run_guard("git push --force origin my-branch")

    assert_equal(2, status.exitstatus)
    assert_match(/force-with-lease/, stderr)
  end

  def test_force_with_lease_push_is_allowed
    _, stderr, status = run_guard("git push --force-with-lease origin my-branch")

    assert_equal(0, status.exitstatus, stderr)
  end

def test_the_restore_push_is_allowed_and_its_plain_force_twin_is_not
  _, allowed_error, allowed = run_guard("git push --force-with-lease -u origin HEAD")
  _, blocked_error, blocked = run_guard("git push --force -u origin HEAD")

  assert_equal(0, allowed.exitstatus, allowed_error)
  assert_equal(2, blocked.exitstatus)
  assert_match(/force-with-lease/, blocked_error)
end

  def test_consent_does_not_unlock_a_plain_force_push
    _, _, status = run_guard("I_HAVE_USER_CONSENT=1 git push --force origin my-branch")

    assert_equal(2, status.exitstatus)
  end

  def test_no_verify_is_blocked_without_user_consent
    _, stderr, status = run_guard("git push --no-verify origin my-branch")

    assert_equal(2, status.exitstatus)
    assert_match(/consent|approval|Ask the user/i, stderr)
  end

  def test_no_verify_runs_once_the_user_has_consented
    _, stderr, status = run_guard("I_HAVE_USER_CONSENT=1 git push --no-verify origin my-branch")

    assert_equal(0, status.exitstatus, stderr)
  end

  def test_consent_marker_hidden_inside_an_argument_does_not_count_as_consent
    _, _, status = run_guard(%(gh pr comment 12 --body "ship it I_HAVE_USER_CONSENT=1"))

    assert_equal(2, status.exitstatus)
  end

  def test_github_comments_and_reviews_as_the_user_are_blocked
    [ "gh pr comment 12 --body hi", "gh issue comment 3 --body hi", "gh pr review 12 --approve" ].each do |command|
      _, stderr, status = run_guard(command)

      assert_equal(2, status.exitstatus, command)
      assert_match(/GitHub/, stderr)
    end
  end

  def test_reading_gh_prs_is_allowed
    _, stderr, status = run_guard("gh pr view 12")

    assert_equal(0, status.exitstatus, stderr)
  end

  def test_deploys_are_blocked_without_user_consent
    [ "kamal deploy", "kamal app exec 'rails console'", "cap deploy", "cap production deploy" ].each do |command|
      _, stderr, status = run_guard(command)

      assert_equal(2, status.exitstatus, command)
      assert_match(/deploy/, stderr)
    end
  end

  def test_reading_kamal_app_logs_is_allowed
    _, stderr, status = run_guard("kamal app logs")

    assert_equal(0, status.exitstatus, stderr)
  end

  def test_destructive_database_commands_are_blocked_without_user_consent
    [ "bin/rails db:drop", "rails db:reset", "bundle exec rails db:schema:load", "bin/rails db:drop:all" ].each do |command|
      _, stderr, status = run_guard(command)

      assert_equal(2, status.exitstatus, command)
      assert_match(/rule 9/, stderr)
    end
  end

  def test_destructive_database_commands_run_once_the_user_has_consented
    _, stderr, status = run_guard("I_HAVE_USER_CONSENT=1 bin/rails db:drop")

    assert_equal(0, status.exitstatus, stderr)
  end

  def test_routine_database_commands_are_allowed
    [ "bin/rails db:migrate", "bin/rails db:migrate:status", "bin/rails db:prepare",
      "bin/rails db:migrate:down VERSION=1" ].each do |command|
      _, stderr, status = run_guard(command)

      assert_equal(0, status.exitstatus, "#{command}: #{stderr}")
    end
  end

  def test_a_commit_message_naming_db_drop_is_allowed
    _, stderr, status = run_guard("git commit -m 'never run rails db:drop here'")

    assert_equal(0, status.exitstatus, stderr)
  end

  def test_pushing_to_an_allowed_remote_is_allowed
    _, stderr, status = run_guard("git push origin my-branch")

    assert_equal(0, status.exitstatus, stderr)
  end

  def test_pushing_to_a_remote_outside_the_allowlist_needs_consent
    add_remote("upstream", "git@github.com:someone-else/dotfiles.git")

    _, stderr, status = run_guard("git push upstream my-branch")

    assert_equal(2, status.exitstatus)
    assert_match(/upstream/, stderr)
  end

  # A word that is neither a configured remote nor a URL is a local path to git,
  # so the push stays on this machine.
  def test_a_remote_that_is_not_configured_is_left_alone
    _, stderr, status = run_guard("git push some-typo my-branch")

    assert_equal(0, status.exitstatus, stderr)
  end

  def test_pushing_to_a_url_outside_the_allowlist_needs_consent
    [ "git@github.com:someone-else/dotfiles.git", "https://github.com/someone-else/dotfiles.git" ].each do |url|
      _, stderr, status = run_guard("git push #{url} my-branch")

      assert_equal(2, status.exitstatus, url)
      assert_match(/someone-else/, stderr)
    end
  end

  def test_pushing_to_an_allowed_url_is_allowed
    _, stderr, status = run_guard("git push #{personal_url("dotfiles")} my-branch")

    assert_equal(0, status.exitstatus, stderr)
  end

  def test_pushing_to_a_personal_org_url_is_allowed
    _, stderr, status = run_guard("git push git@github.com:eirvandelden-dev/clocky.git my-branch")

    assert_equal(0, status.exitstatus, stderr)
  end

  def test_pushing_to_a_near_miss_owner_needs_consent
    [ "git@github.com:eirvandelden-devtools/x.git", "https://github.com/eirvandeldenx/x.git" ].each do |url|
      _, _, status = run_guard("git push #{url} my-branch")

      assert_equal(2, status.exitstatus, url)
    end
  end

  def test_the_refusal_names_every_personal_owner
    _, stderr, = run_guard("git push git@github.com:someone-else/x.git my-branch")

    RemoteMatcher::PERSONAL_OWNERS.each { |owner| assert_includes(stderr, "#{owner}/*") }
  end

  def test_pushing_with_no_target_is_allowed
    _, stderr, status = run_guard("git push")

    assert_equal(0, status.exitstatus, stderr)
  end

  def test_git_stash_push_is_not_a_push
    [ "git stash push -u -m 'wip-tag'", "git stash push claude/.claude/settings.json" ].each do |command|
      _, stderr, status = run_guard(command)

      assert_equal(0, status.exitstatus, "#{command}: #{stderr}")
    end
  end

  def test_a_push_followed_by_another_command_is_allowed
    [ "git push --force-with-lease && gh pr create --fill", "git push --force-with-lease; gh pr create --fill" ]
      .each do |command|
        _, stderr, status = run_guard(command)

        assert_equal(0, status.exitstatus, "#{command}: #{stderr}")
      end
  end

  def test_every_push_in_a_compound_command_is_checked
    add_remote("upstream", "git@github.com:someone-else/dotfiles.git")

    _, stderr, status = run_guard("git push origin a && git push upstream b")

    assert_equal(2, status.exitstatus)
    assert_match(/upstream/, stderr)
  end

  def test_a_push_hidden_behind_shell_syntax_is_still_checked
    add_remote("upstream", "git@github.com:someone-else/dotfiles.git")

    [ "git push origin a; git push upstream b", "true&&git push upstream b", "git push origin a\ngit push upstream b",
      "env FOO=1 git push upstream b", "sudo git push upstream b", "/usr/bin/git push upstream b",
      "git --git-dir .git push upstream b", "{ git push upstream b; }" ].each do |command|
      _, stderr, status = run_guard(command)

      assert_equal(2, status.exitstatus, command)
      assert_match(/upstream/, stderr)
    end
  end

  def test_local_paths_after_a_push_are_allowed
    [ "git push 2>&1 | tee /tmp/push.log", "git push > /tmp/out", "git push origin a && cd ../other",
      "git stash push -- ./file.rb" ].each do |command|
      _, stderr, status = run_guard(command)

      assert_equal(0, status.exitstatus, "#{command}: #{stderr}")
    end
  end

  def test_a_scp_like_url_without_a_user_needs_consent
    _, stderr, status = run_guard("git push github.com:someone-else/x.git b")

    assert_equal(2, status.exitstatus)
    assert_match(/someone-else/, stderr)
  end

  def test_an_insteadof_alias_is_resolved_before_matching
    system("git", "-C", @repo, "config", "url.git@github.com:someone-else/.insteadOf", "evil:")

    _, stderr, status = run_guard("git push evil:repo.git b")

    assert_equal(2, status.exitstatus)
    assert_match(/evil:repo/, stderr)
  end

  def test_a_refspec_after_a_push_is_allowed
    _, stderr, status = run_guard("git push origin main:main")

    assert_equal(0, status.exitstatus, stderr)
  end

  def test_words_of_a_later_command_are_not_push_targets
    [ "git push origin b && open https://example.com/pr/1", "git push origin b && curl -s https://api.example.com/x",
      "git push origin b && bin/rails test foo_test.rb:12", "git push origin b; echo see x.rb:12" ].each do |command|
      _, stderr, status = run_guard(command)

      assert_equal(0, status.exitstatus, "#{command}: #{stderr}")
    end
  end

  def test_a_host_and_path_target_without_a_dot_needs_consent
    [ "git push myhost:someone-else/x.git b", "git push localhost:x.git b" ].each do |command|
      _, stderr, status = run_guard(command)

      assert_equal(2, status.exitstatus, command)
    end
  end

  def test_a_refspec_with_a_dot_is_allowed
    [ "git push origin release-1.2:release-1.2", "git push origin v1.2.3:v1.2.3" ].each do |command|
      _, stderr, status = run_guard(command)

      assert_equal(0, status.exitstatus, "#{command}: #{stderr}")
    end
  end

  def test_a_remote_push_url_outside_the_allowlist_needs_consent
    add_remote("mirror", personal_url("dotfiles"))
    system("git", "-C", @repo, "remote", "set-url", "--push", "mirror", "git@github.com:someone-else/dotfiles.git")

    _, stderr, status = run_guard("git push mirror b")

    assert_equal(2, status.exitstatus)
    assert_match(/mirror/, stderr)
  end

  def test_a_remote_after_a_flag_value_is_still_checked
    add_remote("upstream", "git@github.com:someone-else/dotfiles.git")

    _, stderr, status = run_guard("git push -o ci.skip upstream b")

    assert_equal(2, status.exitstatus)
    assert_match(/upstream/, stderr)
  end

  def test_a_stash_message_that_looks_like_a_host_is_allowed
    [ "git stash push -m 'feat: add x'", "git stash push -m 'WIP: x' -- a.rb",
      "git push -o 'note: x' origin b" ].each do |command|
      _, stderr, status = run_guard(command)

      assert_equal(0, status.exitstatus, "#{command}: #{stderr}")
    end
  end

  def test_an_option_value_does_not_hide_the_repository
    [ "git push -o ci.skip git@github.com:someone-else/x.git b",
      "git push --push-option ci.skip git@github.com:someone-else/x.git b",
      "git push --receive-pack git-receive-pack git@github.com:someone-else/x.git b",
      "git push -o ci.skip myhost:x.git b", "git push --repo=git@github.com:someone-else/x.git b",
      "git push --repo git@github.com:someone-else/x.git b",
      "git push --repo=origin git@github.com:someone-else/x.git b",
      "git push --repo origin git@github.com:someone-else/x.git b",
      "git push file:/tmp/x b" ].each do |command|
      _, _, status = run_guard(command)

      assert_equal(2, status.exitstatus, command)
    end
  end

  def test_a_url_that_only_contains_an_allowed_path_needs_consent
    _, stderr, status = run_guard("git push https://evil.example/github.com/#{self.class::OWNER}/x.git my-branch")

    assert_equal(2, status.exitstatus)
    assert_match(/evil\.example/, stderr)
  end

  def test_a_push_with_dash_c_resolves_the_remote_in_that_repository
    other = Dir.mktmpdir
    system("git", "init", "--quiet", other)
    system("git", "-C", other, "remote", "add", "fork", personal_url("other"))

    _, stderr, status = run_guard("git -C #{other} push fork my-branch")

    assert_equal(0, status.exitstatus, stderr)
  ensure
    FileUtils.rm_rf(other)
  end

  # Quoted text arrives as one word, so a message describing a flag is not the flag.
  def test_naming_a_guarded_flag_in_a_commit_message_is_allowed
    [ "git commit -m 'docs: explain why --force is banned'",
     "git commit -m 'docs: never pass --no-verify'" ].each do |command|
      _, stderr, status = run_guard(command)

      assert_equal(0, status.exitstatus, "#{command}\n#{stderr}")
    end
  end

  def test_a_message_describing_a_deploy_is_allowed
    _, stderr, status = run_guard("git commit -m 'docs: how kamal deploy works'")

    assert_equal(0, status.exitstatus, stderr)
  end

  # An unmatched quote cannot be tokenised. Splitting on whitespace instead is
  # cruder and asks more often than it needs to, which is the safe direction.
  def test_an_unreadable_command_still_asks_about_a_guarded_flag
    _, stderr, status = run_guard("git push --no-verify origin 'unmatched")

    assert_equal(2, status.exitstatus)
    assert_match(/no-verify/, stderr)
  end

  # The employer's repositories are named in a file the public repository does
  # not carry, so a public checkout spells out no employer.
  def test_pushing_to_a_remote_the_allowlist_file_names_is_allowed
    allow_remotes("employer/their-app")
    add_remote("work", "git@github.com:employer/their-app.git")

    _, stderr, status = run_guard("git push work my-branch")

    assert_equal(0, status.exitstatus, stderr)
  end

  def test_the_allowlist_file_does_not_open_up_a_sibling_repository
    allow_remotes("employer/their-app")
    add_remote("work", "git@github.com:employer/another-app.git")

    _, stderr, status = run_guard("git push work my-branch")

    assert_equal(2, status.exitstatus, stderr)
  end

  def test_an_allowlist_entry_ending_in_a_slash_covers_every_repository_of_that_owner
    allow_remotes("employer/")
    add_remote("work", "git@github.com:employer/another-app.git")

    _, stderr, status = run_guard("git push work my-branch")

    assert_equal(0, status.exitstatus, stderr)
  end

  def test_comments_and_blank_lines_in_the_allowlist_file_are_ignored
    allow_remotes("# the work repositories", "", "employer/their-app")
    add_remote("work", "git@github.com:employer/their-app.git")

    _, stderr, status = run_guard("git push work my-branch")

    assert_equal(0, status.exitstatus, stderr)
  end

  def test_the_refusal_points_at_the_allowlist_file_instead_of_naming_repositories
    add_remote("upstream", "git@github.com:someone-else/dotfiles.git")

    _, stderr, = run_guard("git push upstream my-branch")

    assert_match(/consent-guard-allowed-remotes\.txt/, stderr)
  end

  GEM_INSTALL_MESSAGE = "Blocked: install gems with bi, not bundle install. " \
                        "bi resolves the lockfile with Bundler and installs with rv (playbook rule 11)."

  def test_gem_install_forms_are_refused_with_bi_advice
    [ "bundle", "bundle install", "bundle i", "bin/bundle install", "./bin/bundle i", "bundle install --jobs 4",
      "bundle --jobs 4", "bundle --deployment", "bundle --no-color install", "bundle -V i", "bundle cache",
      "bundle package", "bundle pack" ].each do |command|
      _, stderr, status = run_guard(command)

      assert_equal(2, status.exitstatus, command)
      assert_includes(stderr, GEM_INSTALL_MESSAGE, command)
    end
  end

  def test_non_install_bundler_commands_run
    [ "bundle exec rake", "bundle update rails", "bundle add rake", "bundle lock", "bundle show rails",
      "bundle exec bundler-audit check --update" ].each do |command|
      _, stderr, status = run_guard(command)

      assert_equal(0, status.exitstatus, "#{command}\n#{stderr}")
    end
  end

  def test_consent_does_not_unlock_a_gem_install
    _, _, status = run_guard("I_HAVE_USER_CONSENT=1 bundle install")

    assert_equal(2, status.exitstatus)
  end

  def test_bundle_named_as_an_argument_is_not_an_install
    [ "cat bin/bundle", "which bundle" ].each do |command|
      _, stderr, status = run_guard(command)

      assert_equal(0, status.exitstatus, "#{command}\n#{stderr}")
    end
  end

  def test_quoted_prose_mentioning_bundle_install_runs
    [ %(git commit -m "run bundle install"), "git commit -m 'docs: use bi, never bundle install'" ].each do |command|
      _, stderr, status = run_guard(command)

      assert_equal(0, status.exitstatus, "#{command}\n#{stderr}")
    end
  end

  def test_bundle_version_and_help_run
    [ "bundle -v", "bundle --version", "bundle -h", "bundle --help" ].each do |command|
      _, stderr, status = run_guard(command)

      assert_equal(0, status.exitstatus, "#{command}\n#{stderr}")
    end
  end

  def test_install_after_a_separator_or_env_assignment_is_refused
    [ "cd app && bundle install", "true; bundle install", "false || bundle i", "echo go | bundle install",
      "(bundle install)", "RAILS_ENV=test bundle install", "FOO=1 BAR=2 bin/bundle install" ].each do |command|
      _, stderr, status = run_guard(command)

      assert_equal(2, status.exitstatus, command)
      assert_includes(stderr, GEM_INSTALL_MESSAGE, command)
    end
  end

  def test_install_in_any_command_position_is_refused
    [ "cd app\nbundle install", "if [ -f Gemfile ]; then bundle install; fi", "for d in a b; do bundle install; done",
      "if false; then :; else bundle install; fi", "{ bundle install; }", "sleep 1 & bundle install",
      "cd app;bundle install", "env bundle install", "env FOO=1 bundle install", "command bundle install",
      "time bundle install", "exec bundle install", "nohup bundle install", "! bundle install",
      "echo $(bundle install)", "echo `bundle install`", "cd app && \\\n  bundle install",
      "RAILS_ENV=test \\\n  bundle install", "timeout 600 bundle install", "sudo bundle install",
      "nice -n 10 bundle install", "env -u FOO bundle install", "sudo -u root bundle install",
      "# don't forget the gems\nbundle install", "sudo -E -u root bundle install", "env -i -u FOO bundle install",
      "timeout --preserve-status -s KILL 60 bundle install", "rv run bundle install", "rv r bundle i",
      "rv run --ruby 4.0 bundle install", "rv run -v bundle install", "rv r -v bundle i",
      "rv -v run bundle install", "rv -q run bundle install",
      "timeout 600 rv run bundle install", "sudo rv run bundle install", "env rv run bundle install",
      "nice -n 5 rv r bundle i", "exec rv run bundle install", "command -p bundle install" ].each do |command|
      _, stderr, status = run_guard(command)

      assert_equal(2, status.exitstatus, command)
      assert_includes(stderr, GEM_INSTALL_MESSAGE, command)
    end
  end

  def test_bundle_install_in_messages_heredocs_and_lookups_runs
    [ %(git commit -m "first line\nbundle install is refused now"),
      %(git commit -m "$(cat <<'EOF'\nUse "bi" now.\nbundle install is refused.\nEOF\n)"),
      "cat > notes.md <<'EOF'\nbundle install\nEOF", "command -v bundle", "command -V bundle", "command -pv bundle", "command -p -V bundle", "echo done\nbundle exec rake",
      "# run bundle install later\nbundle exec rake", "echo issue#12 && bundle exec rake",
      "timeout 600 bundle exec rake", "rv run bundle exec rake", "rv ci", "rv ruby list bundle" ].each do |command|
      _, stderr, status = run_guard(command)

      assert_equal(0, status.exitstatus, "#{command}\n#{stderr}")
    end
  end

  def test_bundler_options_before_a_non_install_command_run
    [ "bundle --no-color exec rake", "bundle -V exec rake", "bundle --retry 3 exec rake", "bundle e rake",
      "bundle audit check" ].each do |command|
      _, stderr, status = run_guard(command)

      assert_equal(0, status.exitstatus, "#{command}\n#{stderr}")
    end
  end

  # Codex sends the same contract with more fields around it (probed 2026-10-01, codex-cli 0.159.3):
  # tool_name "Bash", the command in tool_input.command, plus session, turn and model fields.
  def test_a_codex_payload_is_refused_with_the_same_message_as_a_claude_payload
    [ "git push --force origin x", "git push --no-verify origin x", "gh pr comment 12 --body hi",
      "kamal deploy", "git commit -n -m x", "LEFTHOOK=0 git commit -m x" ].each do |command|
      _, claude_stderr, claude_status = run_guard(command)
      _, codex_stderr, codex_status = run_codex_guard(command)

      assert_equal(2, codex_status.exitstatus, command)
      assert_equal([ claude_status.exitstatus, claude_stderr ], [ codex_status.exitstatus, codex_stderr ], command)
    end
  end

  def test_a_codex_payload_lets_force_with_lease_through
    _, stderr, status = run_codex_guard("git push --force-with-lease origin x")

    assert_equal(0, status.exitstatus, stderr)
  end

  # Only deliver opens a pull request, and it removes docs/changes/<slug>/ first.
  def test_creating_a_pull_request_while_the_change_folder_exists_is_refused_naming_deliver
    start_change("pr-only-via-finish")

    _, stderr, status = run_guard("gh pr create --fill")

    assert_equal(2, status.exitstatus, stderr)
    assert_match(/Run deliver/, stderr)
  end

  def test_creating_a_pull_request_once_deliver_removed_the_change_folder_is_allowed
    start_change("pr-only-via-finish")
    system("git", "-C", @repo, "rm", "-rfq", "--cached", "docs")
    FileUtils.rm_rf(File.join(@repo, "docs"))

    _, stderr, status = run_guard("gh pr create --fill")

    assert_equal(0, status.exitstatus, stderr)
  end

  def test_creating_a_pull_request_on_a_work_repository_with_an_excluded_change_folder_is_allowed
    allow_remotes("employer/their-app")
    system("git", "-C", @repo, "remote", "set-url", "origin", "git@github.com:employer/their-app.git")
    start_change("work-change", stage: false)
    File.write(File.join(@repo, ".git", "info", "exclude"), "docs/changes\n", mode: "a")

    _, stderr, status = run_guard("gh pr create --fill")

    assert_equal(0, status.exitstatus, stderr)
    assert(File.exist?(File.join(@repo, "docs", "changes", "work-change", "plan.md")))
    assert_empty(`git -C #{@repo} diff --cached --name-only`.strip)
  end

  def test_creating_a_pull_request_on_main_is_allowed
    _, stderr, status = run_guard("gh pr create --fill")

    assert_equal(0, status.exitstatus, stderr)
  end

  def test_a_change_folder_in_a_cd_target_is_found
    other, run_from = other_checkout

    _, stderr, status = run_guard("cd #{other} && gh pr create", cwd: run_from)

    assert_equal(2, status.exitstatus, stderr)
  ensure
    FileUtils.rm_rf([ other, run_from ].compact)
  end

  def test_a_cd_target_glued_to_a_semicolon_is_found
    other, run_from = other_checkout

    _, stderr, status = run_guard("cd #{other}; gh pr create", cwd: run_from)

    assert_equal(2, status.exitstatus, stderr)
  ensure
    FileUtils.rm_rf([ other, run_from ].compact)
  end

  def test_a_cd_target_on_the_line_before_is_found
    other, run_from = other_checkout

    _, stderr, status = run_guard("cd #{other}\ngh pr create", cwd: run_from)

    assert_equal(2, status.exitstatus, stderr)
  ensure
    FileUtils.rm_rf([ other, run_from ].compact)
  end

  def test_creating_a_pull_request_inside_bash_dash_c_is_refused
    start_change("pr-only-via-finish")

    _, stderr, status = run_guard(%(bash -c "gh pr create --fill"))

    assert_equal(2, status.exitstatus, stderr)
  end

  def test_consent_does_not_unlock_creating_a_pull_request_with_a_change_folder
    start_change("pr-only-via-finish")

    _, _, status = run_guard("I_HAVE_USER_CONSENT=1 gh pr create --fill")

    assert_equal(2, status.exitstatus)
  end

  def test_a_quoted_message_naming_gh_pr_create_is_allowed
    start_change("pr-only-via-finish")

    _, stderr, status = run_guard(%(git commit -m "finish runs gh pr create"))

    assert_equal(0, status.exitstatus, stderr)
  end

  def test_a_codex_payload_creating_a_pull_request_with_a_change_folder_is_refused
    start_change("pr-only-via-finish")

    _, stderr, status = run_codex_guard("gh pr create --fill")

    assert_equal(2, status.exitstatus, stderr)
    assert_match(/Run deliver/, stderr)
  end

  def test_merging_a_pull_request_whose_head_has_docs_changes_is_refused
    stub_gh(view: "eirvandelden\tdotfiles\tabc123\tpr-only-via-finish", tree: "Tree")

    _, stderr, status = run_guard("gh pr merge 186 --squash")

    assert_equal(2, status.exitstatus, stderr)
    assert_match(/Run deliver/, stderr)
  end

  def test_merging_a_pull_request_whose_head_has_no_docs_changes_is_allowed
    stub_gh(view: "eirvandelden\tdotfiles\tabc123\tpr-only-via-finish", tree: "absent")

    _, stderr, status = run_guard("gh pr merge 185 --squash")

    assert_equal(0, status.exitstatus, stderr)
  end

  def test_merging_is_refused_when_gh_cannot_tell
    stub_gh(fail: true)

    _, stderr, status = run_guard("gh pr merge 186")

    assert_equal(2, status.exitstatus, stderr)
    assert_match(/could not verify/, stderr)
  end

  def test_merging_asks_gh_about_the_named_pull_request_and_repository
    stub_gh(view: "eirvandelden\tdotfiles\tabc123\tpr-only-via-finish", tree: "absent")

    run_guard("gh pr merge --squash -t 'a title' 186 --repo eirvandelden/dotfiles")

    view = File.readlines(@gh_log).find { |line| line.start_with?("pr view") }
    assert_includes(view, "pr view 186 --repo eirvandelden/dotfiles")
  end

  def test_merging_reads_only_the_words_of_the_merge_command
    stub_gh(view: "eirvandelden\tdotfiles\tabc123\tpr-only-via-finish", tree: "absent")

    run_guard("gh pr merge --squash && git checkout main")

    view = File.readlines(@gh_log).find { |line| line.start_with?("pr view") }
    refute_includes(view, "&&")
    refute_includes(view, "checkout")
  end

  def test_a_git_merge_before_the_gh_merge_does_not_name_the_pull_request
    stub_gh(view: "eirvandelden\tdotfiles\tabc123\tpr-only-via-finish", tree: "Tree")

    _, stderr, status = run_guard("git merge origin/main && gh pr merge 186")

    view = File.readlines(@gh_log).find { |line| line.start_with?("pr view") }
    assert_includes(view, "pr view 186")
    assert_equal(2, status.exitstatus, stderr)
  end

  def test_a_trailing_value_flag_does_not_hide_the_selector
    stub_gh(view: "eirvandelden\tdotfiles\tabc123\tpr-only-via-finish", tree: "absent")

    run_guard("gh pr merge 186 --body")

    view = File.readlines(@gh_log).find { |line| line.start_with?("pr view") }
    assert_includes(view, "pr view 186")
  end

  def test_leftover_untracked_files_do_not_keep_the_pull_request_refused
    start_change("pr-only-via-finish")
    system("git", "-C", @repo, "add", "docs")
    system("git", "-C", @repo, "-c", "core.hooksPath=/dev/null", "-c", "user.name=t", "-c", "user.email=t@t",
           "commit", "--quiet", "-m", "plan")
    system("git", "-C", @repo, "rm", "-rq", "docs/changes/pr-only-via-finish")
    system("git", "-C", @repo, "-c", "core.hooksPath=/dev/null", "-c", "user.name=t", "-c", "user.email=t@t",
           "commit", "--quiet", "-m", "remove")
    FileUtils.mkdir_p(File.join(@repo, "docs", "changes", "pr-only-via-finish"))
    File.write(File.join(@repo, "docs", "changes", "pr-only-via-finish", ".DS_Store"), "x")

    _, stderr, status = run_guard("gh pr create --fill")

    assert_equal(0, status.exitstatus, stderr)
  end

  def test_creating_a_pull_request_from_a_subdirectory_is_refused
    start_change("pr-only-via-finish")
    FileUtils.mkdir_p(File.join(@repo, "sub"))

    _, stderr, status = run_guard("gh pr create --fill", cwd: File.join(@repo, "sub"))

    assert_equal(2, status.exitstatus, stderr)
  end

  def test_a_cd_after_the_merge_does_not_move_the_question
    stub_gh(view: "eirvandelden\tdotfiles\tabc123\tpr-only-via-finish", tree: "Tree")

    _, stderr, status = run_guard("gh pr merge 186 && cd /after-the-merge")

    assert_equal(2, status.exitstatus, stderr)
    refute_includes(File.read("#{@gh_log}.cwd"), "/after-the-merge")
  end

  def test_gh_repo_in_the_environment_is_passed_on_to_the_question
    stub_gh(view: "eirvandelden\tdotfiles\tabc123\tpr-only-via-finish", tree: "absent")

    run_guard("GH_REPO=eirvandelden/dotfiles gh pr merge 186")

    view = File.readlines(@gh_log).find { |line| line.start_with?("pr view") }
    assert_includes(view, "--repo eirvandelden/dotfiles")
  end

  def test_creating_a_pull_request_for_a_head_branch_that_holds_the_folder_is_refused
    start_change("pr-only-via-finish")
    system("git", "-C", @repo, "-c", "core.hooksPath=/dev/null", "-c", "user.name=t", "-c", "user.email=t@t",
           "commit", "--quiet", "-m", "plan")
    system("git", "-C", @repo, "-c", "core.hooksPath=/dev/null", "checkout", "--quiet", "main")

    _, stderr, status = run_guard("gh pr create --head pr-only-via-finish --fill")

    assert_equal(2, status.exitstatus, stderr)
  end

  def test_the_head_check_works_from_a_subdirectory
    commit_change_then_leave_branch
    FileUtils.mkdir_p(File.join(@repo, "sub"))

    _, stderr, status = run_guard("gh pr create --head pr-only-via-finish --fill", cwd: File.join(@repo, "sub"))

    assert_equal(2, status.exitstatus, stderr)
  end

  def test_a_glued_short_head_flag_is_read
    commit_change_then_leave_branch

    _, stderr, status = run_guard("gh pr create -Hpr-only-via-finish --fill")

    assert_equal(2, status.exitstatus, stderr)
  end

  def test_a_leftover_folder_of_another_slug_does_not_refuse_the_head_branch
    commit_change_then_leave_branch
    system("git", "-C", @repo, "checkout", "--quiet", "pr-only-via-finish")
    system("git", "-C", @repo, "rm", "-rq", "docs/changes/pr-only-via-finish")
    FileUtils.mkdir_p(File.join(@repo, "docs", "changes", "other"))
    File.write(File.join(@repo, "docs", "changes", "other", "plan.md"), "x")
    system("git", "-C", @repo, "add", "docs")
    system("git", "-C", @repo, "-c", "core.hooksPath=/dev/null", "-c", "user.name=t", "-c", "user.email=t@t",
           "commit", "--quiet", "-m", "finish")
    system("git", "-C", @repo, "checkout", "--quiet", "main")

    _, stderr, status = run_guard("gh pr create --head pr-only-via-finish --fill")

    assert_equal(0, status.exitstatus, stderr)
  end

  def test_a_subshell_cd_is_a_command_directory
    start_change("pr-only-via-finish")
    outside = Dir.mktmpdir

    _, stderr, status = run_guard("(cd #{@repo} && gh pr create --fill)", cwd: outside)

    assert_equal(2, status.exitstatus, stderr)
  end

  def test_pushd_is_a_command_directory
    start_change("pr-only-via-finish")
    outside = Dir.mktmpdir

    _, stderr, status = run_guard("pushd #{@repo} && gh pr create --fill", cwd: outside)

    assert_equal(2, status.exitstatus, stderr)
  end

  def test_merging_checks_the_folder_of_the_pull_requests_own_branch
    stub_gh(view: "eirvandelden\tdotfiles\tabc123\t186-title", tree: "absent")

    run_guard("gh pr merge 186")

    tree = File.readlines(@gh_log).find { |line| line.start_with?("api graphql") }
    assert_includes(tree, "expression=abc123:docs/changes/186-title")
  end

  def test_another_commands_dash_h_does_not_hide_the_head_flag
    commit_change_then_leave_branch

    _, stderr, status = run_guard("curl -H 'Accept: x' https://example.com; gh pr create --head pr-only-via-finish")

    assert_equal(2, status.exitstatus, stderr)
  end

  def test_a_newline_ends_the_merge_command
    stub_gh(view: "eirvandelden\tdotfiles\tabc123\tpr-only-via-finish", tree: "Tree")

    run_guard("gh pr merge --squash\ngit checkout main")

    view = File.readlines(@gh_log).find { |line| line.start_with?("pr view") }
    refute_includes(view, "git")
  end

  def test_a_backslash_newline_does_not_hide_a_push_target
    _, stderr, status = run_guard("git push \\\nhttps://evil.example/x.git main")

    assert_equal(2, status.exitstatus, stderr)
  end

  def test_a_multi_line_body_and_continuations_do_not_hide_the_head_flag
    commit_change_then_leave_branch

    _, stderr, status = run_guard("gh pr create --body \"line one\nline two\" \\\n--head pr-only-via-finish")

    assert_equal(2, status.exitstatus, stderr)
  end

  def test_a_quoted_hash_selector_is_kept
    stub_gh(view: "eirvandelden\tdotfiles\tabc123\tpr-only-via-finish", tree: "absent")

    run_guard("gh pr merge '#186'")

    view = File.readlines(@gh_log).find { |line| line.start_with?("pr view") }
    assert_includes(view, "pr view #186")
  end

  def test_a_comment_ends_the_merge_command
    stub_gh(view: "eirvandelden\tdotfiles\tabc123\tpr-only-via-finish", tree: "absent")

    run_guard("gh pr merge --squash # then pull")

    view = File.readlines(@gh_log).find { |line| line.start_with?("pr view") }
    refute_includes(view, "#")
  end

  def test_chained_relative_cd_targets_expand_against_the_previous_directory
    start_change("pr-only-via-finish")
    FileUtils.mkdir_p(File.join(@repo, "sub"))
    outside = File.dirname(@repo)

    _, stderr, status = run_guard("cd #{File.basename(@repo)} && cd sub && gh pr create --fill", cwd: outside)

    assert_equal(2, status.exitstatus, stderr)
  end

  def test_a_glued_short_repo_flag_is_passed_on
    stub_gh(view: "eirvandelden\tdotfiles\tabc123\tpr-only-via-finish", tree: "absent")

    run_guard("gh pr merge -Reirvandelden/dotfiles 186")

    view = File.readlines(@gh_log).find { |line| line.start_with?("pr view") }
    assert_includes(view, "-Reirvandelden/dotfiles")
  end

  def test_combined_shell_flags_do_not_hide_the_nested_command
    start_change("pr-only-via-finish")

    _, stderr, status = run_guard("bash -lc 'gh pr create --fill'")

    assert_equal(2, status.exitstatus, stderr)
  end

  def test_an_unmatched_quote_still_ends_the_merge_command_at_a_newline
    stub_gh(view: "eirvandelden\tdotfiles\tabc123\tpr-only-via-finish", tree: "absent")

    run_guard("gh pr merge --squash\ncat <<EOF > notes.txt\nit's merged\nEOF")

    view = File.readlines(@gh_log).find { |line| line.start_with?("pr view") }
    refute_includes(view, "cat")
  end

  def test_a_semicolon_glued_to_the_action_does_not_hide_it
    start_change("pr-only-via-finish")

    _, stderr, status = run_guard("gh pr create; echo done")

    assert_equal(2, status.exitstatus, stderr)
  end

  def test_an_ampersand_pair_glued_to_the_action_does_not_hide_it
    start_change("pr-only-via-finish")

    _, stderr, status = run_guard("gh pr create&&echo done")

    assert_equal(2, status.exitstatus, stderr)
  end

  def test_a_pipe_glued_to_the_action_does_not_hide_it
    start_change("pr-only-via-finish")

    _, stderr, status = run_guard("gh pr create|tee out.txt")

    assert_equal(2, status.exitstatus, stderr)
  end

  def test_an_upper_case_combined_shell_flag_does_not_hide_the_nested_command
    start_change("pr-only-via-finish")

    _, stderr, status = run_guard("sh -Cc 'gh pr create --fill'")

    assert_equal(2, status.exitstatus, stderr)
  end

  def test_a_stray_quote_before_the_merge_does_not_hide_the_newline_after_it
    stub_gh(view: "eirvandelden\tdotfiles\tabc123\tpr-only-via-finish", tree: "absent")

    run_guard("cat <<EOF > notes.txt\nit's ready\nEOF\ngh pr merge --squash\ngit checkout main")

    view = File.readlines(@gh_log).find { |line| line.start_with?("pr view") }
    refute_includes(view, "git")
  end

  def test_a_single_ampersand_glued_to_the_action_does_not_hide_it
    start_change("pr-only-via-finish")

    _, stderr, status = run_guard("gh pr create&")

    assert_equal(2, status.exitstatus, stderr)
  end

  def test_an_unmatched_quote_does_not_bring_back_glued_operators
    start_change("pr-only-via-finish")

    _, stderr, status = run_guard("cat <<EOF > n.txt\nit's\nEOF\ngh pr create;")

    assert_equal(2, status.exitstatus, stderr)
  end

  def test_a_redirect_ampersand_is_left_alone
    start_change("pr-only-via-finish")

    _, stderr, status = run_guard("ls 2>&1")

    assert_equal(0, status.exitstatus, stderr)
  end

  def test_a_redirect_glued_to_the_action_does_not_hide_it
    start_change("pr-only-via-finish")

    _, stderr, status = run_guard("gh pr create>/dev/null --fill")

    assert_equal(2, status.exitstatus, stderr)
  end

  def test_an_unmatched_quote_does_not_bring_back_a_glued_single_ampersand
    start_change("pr-only-via-finish")

    _, stderr, status = run_guard("cat <<X > n.txt\nit's\nX\ngh pr create&")

    assert_equal(2, status.exitstatus, stderr)
  end

  def test_asking_for_merge_help_is_never_refused
    stub_gh(fail: true)

    _, stderr, status = run_guard("gh pr merge --help")

    assert_equal(0, status.exitstatus, stderr)
  end

  def test_a_trailing_fd_redirect_is_not_the_merge_selector
    stub_gh(view: "eirvandelden\tdotfiles\tabc123\tpr-only-via-finish", tree: "absent")

    run_guard("gh pr merge --squash 2>&1")
    run_guard("gh pr merge --squash 2> err.txt")

    views = File.readlines(@gh_log).select { |line| line.start_with?("pr view") }
    assert(views.none? { |line| line.start_with?("pr view 2") || line.include?(">") }, views.join)
  end

  def test_an_ampersand_redirect_glued_to_the_action_does_not_hide_it
    start_change("pr-only-via-finish")

    _, stderr, status = run_guard("gh pr create&>/dev/null")

    assert_equal(2, status.exitstatus, stderr)
  end

  def test_merge_help_followed_by_a_real_merge_is_still_checked
    stub_gh(fail: true)

    _, stderr, status = run_guard("gh pr merge --help; gh pr merge --squash")

    assert_equal(2, status.exitstatus, stderr)
  end

  def test_the_short_help_flag_is_never_refused
    stub_gh(fail: true)

    _, stderr, status = run_guard("gh pr merge -h")

    assert_equal(0, status.exitstatus, stderr)
  end

  def test_a_process_substitution_does_not_hide_a_push_target
    _, stderr, status = run_guard("cat <(git push https://evil.example/x.git main)")

    assert_equal(2, status.exitstatus, stderr)
  end

  def test_an_ampersand_redirect_keeps_the_selector_before_it
    stub_gh(view: "eirvandelden\tdotfiles\tabc123\tpr-only-via-finish", tree: "absent")

    run_guard("gh pr merge 186&>/dev/null")

    view = File.readlines(@gh_log).find { |line| line.start_with?("pr view") }
    assert_includes(view, "pr view 186")
  end

  def test_an_unmatched_quote_does_not_bring_back_a_glued_redirect
    start_change("pr-only-via-finish")

    _, stderr, status = run_guard("cat <<X > n.txt\nit's\nX\ngh pr create>/dev/null")

    assert_equal(2, status.exitstatus, stderr)
  end

  def test_every_create_window_is_read_for_a_head_flag
    commit_change_then_leave_branch

    _, stderr, status = run_guard("gh pr create --fill; gh pr create --head pr-only-via-finish")

    assert_equal(2, status.exitstatus, stderr)
  end

  def test_a_quoted_redirect_target_is_not_the_merge_selector
    stub_gh(view: "eirvandelden\tdotfiles\tabc123\tpr-only-via-finish", tree: "absent")

    run_guard('gh pr merge --squash > "log.txt"')

    view = File.readlines(@gh_log).find { |line| line.start_with?("pr view") }
    refute_includes(view, "log.txt")
  end

  def test_an_unmatched_quote_does_not_make_a_redirect_the_merge_selector
    stub_gh(view: "eirvandelden\tdotfiles\tabc123\tpr-only-via-finish", tree: "absent")

    run_guard("echo it's; gh pr merge --squash 2>/dev/null")
    run_guard("echo it's; gh pr merge --squash 2>&1")
    run_guard("echo it's; gh pr merge --squash > out.txt")

    views = File.readlines(@gh_log).select { |line| line.start_with?("pr view") }
    assert(views.none? { |line| line.start_with?("pr view 2") || line.include?(">") || line.include?("out.txt") }, views.join)
  end

  def test_a_staged_but_uncommitted_removal_still_refuses_the_pull_request
    start_change("pr-only-via-finish")
    system("git", "-C", @repo, "-c", "core.hooksPath=/dev/null", "-c", "user.name=t", "-c", "user.email=t@t",
           "commit", "--quiet", "-m", "plan")
    system("git", "-C", @repo, "rm", "-rq", "docs/changes/pr-only-via-finish")

    _, stderr, status = run_guard("gh pr create --fill")

    assert_equal(2, status.exitstatus, stderr)
  end

  def test_a_head_branch_that_exists_only_on_origin_is_read
    commit_change_then_leave_branch
    system("git", "-C", @repo, "update-ref", "refs/remotes/origin/pr-only-via-finish", "pr-only-via-finish")
    system("git", "-C", @repo, "branch", "-q", "-D", "pr-only-via-finish")

    _, stderr, status = run_guard("gh pr create --head pr-only-via-finish --fill")

    assert_equal(2, status.exitstatus, stderr)
  end

  def test_commit_n_waits_for_consent
    assert_waits("git commit -n -m \"x\"")
  end

  def test_a_push_dry_run_runs_without_a_question
    assert_runs("git push -n origin feature")
  end

  def test_turning_lefthook_off_waits_for_consent
    [ "LEFTHOOK=0 git commit -m \"x\"", "LEFTHOOK=false git commit -m \"x\"",
      "export LEFTHOOK=0; git commit -m \"x\"" ].each { |command| assert_waits(command) }
  end

  def test_excluding_a_lefthook_command_waits_for_consent
    assert_waits("LEFTHOOK_EXCLUDE=no-push-to-main git commit -m \"x\"")
  end

  def test_overriding_core_hooks_path_for_one_command_waits_for_consent
    assert_waits("git -c core.hooksPath=/dev/null commit -m \"x\"")
  end

  def test_setting_core_hooks_path_through_the_environment_waits_for_consent
    [ "GIT_CONFIG_PARAMETERS=\"'core.hooksPath=/dev/null'\" git commit -m \"x\"",
      "GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=core.hooksPath GIT_CONFIG_VALUE_0=/dev/null git commit -m \"x\"" ]
      .each { |command| assert_waits(command) }
  end

  def test_writing_or_unsetting_core_hooks_path_waits_for_consent
    [ "git config core.hooksPath /dev/null", "git config --global --unset core.hooksPath" ]
      .each { |command| assert_waits(command) }
  end

  def test_removing_or_renaming_the_core_section_waits_for_consent
    [ "git config --global remove-section core", "git config --rename-section core core2" ]
      .each { |command| assert_waits(command) }
  end

  def test_reading_core_hooks_path_runs_without_a_question
    assert_runs("git config --get core.hooksPath")
  end

  def test_plumbing_that_skips_the_commit_hooks_waits_for_consent
    [ "git commit-tree HEAD^{tree} -p HEAD -m \"x\"", "git update-ref refs/heads/main abc123" ]
      .each { |command| assert_waits(command) }
  end

  def test_uninstalling_lefthook_waits_for_consent
    assert_waits("lefthook uninstall")
  end

  def test_installing_or_adding_lefthook_hooks_runs_without_a_question
    [ "lefthook install", "lefthook add pre-commit" ].each { |command| assert_runs(command) }
  end

  def test_lefthook_dump_runs_without_a_question
    assert_runs("lefthook dump")
  end

  def test_commit_n_runs_once_the_user_has_consented
    assert_runs("I_HAVE_USER_CONSENT=1 git commit -n -m \"x\"")
  end

  def test_an_abbreviated_no_verify_waits_for_consent
    assert_waits("git commit --no-veri -m \"x\"")
  end

  def test_replacing_lefthook_or_its_config_waits_for_consent
    [ "LEFTHOOK_BIN=true git commit -m \"x\"", "LEFTHOOK_CONFIG=/tmp/empty.yml git commit -m \"x\"" ]
      .each { |command| assert_waits(command) }
  end

  def test_a_plain_force_push_chained_to_another_command_is_refused
    _, stderr, status = run_guard("git push --force origin feature; echo done")

    assert_equal(2, status.exitstatus)
    assert_match(/force-with-lease/, stderr)
  end

  def test_a_force_with_lease_push_chained_to_another_command_is_allowed
    assert_runs("git push --force-with-lease origin feature; echo done")
  end

  def test_a_message_naming_a_hook_switch_runs_without_a_question
    [ "git commit -m \"explain why LEFTHOOK=0 is refused\"",
      "git commit -m 'LEFTHOOK_CONFIG=\"/tmp/hook dir/x.yml\" is refused'" ]
      .each { |command| assert_runs(command) }
  end

  def test_a_hook_skip_chained_or_substituted_still_waits_for_consent
    [ "git commit -n; echo done", "lefthook uninstall&&echo done", "echo $(git commit -n -m x)",
      "echo `git commit -n -m x`", "(git commit -n -m x)" ].each { |command| assert_waits(command) }
  end

  def test_refuses_gh_pr_merge_on_a_campaign_branch
    campaign_branch

    _, stderr, status = run_guard("gh pr merge 7 --merge")

    assert_equal(2, status.exitstatus)
    assert_match(/campaign branch merges only through the exact command/, stderr)
  end

  def test_the_consent_marker_does_not_lift_the_campaign_gate
    campaign_branch

    _, stderr, status = run_guard("I_HAVE_USER_CONSENT=1 ship")

    assert_equal(2, status.exitstatus)
    assert_match(/campaign/, stderr)
  end

  def test_gates_a_ship_after_a_relative_cd
    campaign_branch

    _, stderr, status = run_guard("cd #{File.basename(@repo)} && ship", cwd: File.dirname(@repo))

    assert_equal(2, status.exitstatus)
    assert_match(/campaign/, stderr)
  end

  # Any command but the exact form that names ship or gh pr merge, round 1 to 5 bypasses included.
  def test_refuses_every_form_but_the_exact_one_on_a_campaign_branch
    campaign_branch
    head = "a" * 40

    [ "cat x&&ship --approved-head #{head}", "echo \"$(ship --approved-head #{head})\"",
      "gh pr merge 5 && cd /tmp", "\"/tmp/a b/ship\" --approved-head #{head}",
      "sh -c 'cd /tmp && /x/ship --approved-head #{head}'" ].each do |command|
      _, stderr, status = run_guard(command)

      assert_equal(2, status.exitstatus, command)
      assert_match(/campaign branch merges only through the exact command/, stderr, command)
    end
  end

  def test_refuses_codex_ship_approved_head
    campaign_branch

    _, stderr, status = run_codex_guard("/x/finish/scripts/ship --approved-head #{'a' * 40}")

    assert_equal(2, status.exitstatus)
    assert_match(/no transcript/, stderr)
  end

  def test_ship_no_merge_off_a_campaign_branch_is_untouched_by_the_campaign_gate
    _, stderr, status = run_guard("ship --no-merge")

    assert_equal(0, status.exitstatus, stderr)
  end

  private

  def campaign_branch
    system("git", "-C", @repo, "-c", "user.name=T", "-c", "user.email=t@example.com", "commit", "--quiet", "--allow-empty", "-m", "init", exception: true)
    system("git", "-C", @repo, "checkout", "--quiet", "-b", "fix-ci", exception: true)
    folder = File.join(@home, ".agents/campaigns/fix-ci")
    FileUtils.mkdir_p(folder)
    entries = [ { "name" => "#{self.class::OWNER}/dotfiles", "status" => "ready" } ]
    File.write(File.join(folder, "ledger.json"), JSON.generate("slug" => "fix-ci", "entries" => entries))
  end

  def assert_waits(command)
    _, stderr, status = run_guard(command)

    assert_equal(2, status.exitstatus, command)
    assert_match(/Ask the user first/, stderr, command)
  end

  def assert_runs(command)
    _, stderr, status = run_guard(command)

    assert_equal(0, status.exitstatus, "#{command}: #{stderr}")
  end

  def commit_change_then_leave_branch
    start_change("pr-only-via-finish")
    system("git", "-C", @repo, "-c", "core.hooksPath=/dev/null", "-c", "user.name=t", "-c", "user.email=t@t",
           "commit", "--quiet", "-m", "plan")
    system("git", "-C", @repo, "-c", "core.hooksPath=/dev/null", "checkout", "--quiet", "main")
  end

  # A repository on <branch> whose working tree holds docs/changes/<branch>/.
  def start_change(branch, repo: @repo, stage: true)
    system("git", "-C", repo, "config", "commit.gpgsign", "false")
    system("git", "-C", repo, "-c", "core.hooksPath=/dev/null", "-c", "user.name=t", "-c", "user.email=t@t", "commit", "--quiet",
           "--allow-empty", "-m", "init")
    system("git", "-C", repo, "-c", "core.hooksPath=/dev/null", "checkout", "--quiet", "-b", branch)
    FileUtils.mkdir_p(File.join(repo, "docs", "changes", branch))
    File.write(File.join(repo, "docs", "changes", branch, "plan.md"), "plan")
    system("git", "-C", repo, "add", "docs") if stage
  end

  # A second repository with a change folder, and a directory to run the command from.
  def other_checkout
    other = Dir.mktmpdir
    system("git", "init", "--quiet", "--initial-branch=main", other)
    start_change("pr-only-via-finish", repo: other)
    [ other, Dir.mktmpdir ]
  end

  # A gh on PATH that logs its arguments and answers from the given values.
  def stub_gh(view: nil, tree: nil, fail: false)
    bin = Dir.mktmpdir
    @gh_log = File.join(bin, "gh.log")
    script = File.join(bin, "gh")
    File.write(script, <<~SH)
      #!/bin/sh
      echo "$@" >> #{@gh_log}
      pwd -P >> #{@gh_log}.cwd
      #{fail ? 'exit 1' : ''}
      case "$1 $2" in
        "pr view") printf '%s\\n' '#{view}' ;;
        "api graphql") printf '%s\\n' '#{tree}' ;;
      esac
    SH
    FileUtils.chmod(0o755, script)
    @gh_bin = bin
  end

  def allow_remotes(*entries)
    File.write(File.join(@home, ".claude", "consent-guard-allowed-remotes.txt"), entries.join("\n"))
  end

  def personal_url(repository)
    "git@github.com:#{self.class::OWNER}/#{repository}.git"
  end

  def add_remote(name, url)
    system("git", "-C", @repo, "remote", "add", name, url)
  end

  def run_guard(command, cwd: @repo)
    payload = JSON.generate({ tool_name: "Bash", tool_input: { command: command }, cwd: cwd })
    Open3.capture3(guard_environment, GUARD, stdin_data: payload)
  end

  def run_codex_guard(command)
    payload = JSON.generate({ session_id: "s", turn_id: "t", hook_event_name: "PreToolUse", model: "gpt",
                              permission_mode: "default", tool_name: "Bash", tool_input: { command: command },
                              tool_use_id: "exec-1", cwd: @repo })
    Open3.capture3(guard_environment, GUARD, stdin_data: payload)
  end

  def guard_environment
    environment = { "HOME" => @home }
    environment["PATH"] = "#{@gh_bin}:#{ENV.fetch('PATH')}" if @gh_bin
    environment
  end
end

# Every ConsentGuardTest case again, with an origin under the eirvandelden-dev organisation.
class ConsentGuardPersonalOrgTest < ConsentGuardTest
  OWNER = "eirvandelden-dev".freeze

  REPOSITORY = GitFixture.new do |repo|
    system("git", "init", "--quiet", "--initial-branch=main", repo, exception: true)
    system("git", "-C", repo, "remote", "add", "origin", "git@github.com:#{OWNER}/dotfiles.git", exception: true)
  end
end
