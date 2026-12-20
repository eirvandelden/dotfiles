#!/usr/bin/env ruby
require "minitest/autorun"
require "fileutils"
require "json"
require "open3"
require "tmpdir"
require_relative "isolated_git"
require_relative "../claude/.claude/hooks/merge_approval"

# MergeApproval lets a campaign branch merge only through one exact command form, on a head Etienne
# ticked in an AskUserQuestion option of this session's transcript. Every other command that names
# ship or gh pr merge is refused wherever a campaign branch may be its directory.
class MergeApprovalTest < Minitest::Test
  SLUG = "fix-ci".freeze
  HEAD = ("a" * 40).freeze
  OTHER_LABEL = "Merge eirvandelden/other#2@#{'b' * 12}".freeze
  LABEL = "Merge eirvandelden/app#7@#{'a' * 12}".freeze
  QUESTION = "Which PRs merge?".freeze
  NONE = "Merge none of these".freeze
  SHIP = "/x/finish/scripts/ship".freeze
  EXACT = "#{SHIP} --approved-head #{HEAD}".freeze

  def setup
    @home = Dir.mktmpdir("home")
    @repo = File.join(@home, "app")
    @bin = File.join(@home, "bin")
    FileUtils.mkdir_p([ @repo, @bin ])
    Open3.capture2e("git", "init", "-q", "-b", SLUG, @repo)
    Open3.capture2e("git", "-C", @repo, "remote", "add", "origin", "git@github.com:eirvandelden/app.git")
    Open3.capture2e("git", "-C", @repo, "-c", "user.name=T", "-c", "user.email=t@example.com", "commit", "-q", "--allow-empty", "-m", "init")
    File.write(File.join(@bin, "gh"), "#!/bin/sh\ncase \"$PWD\" in */other) echo '[{\"number\":2}]' ;; *) echo '[{\"number\":7}]' ;; esac\n")
    FileUtils.chmod(0o755, File.join(@bin, "gh"))
    @old = ENV.to_h.slice("HOME", "PATH")
    ENV["HOME"] = @home
    ENV["PATH"] = "#{@bin}:#{@old['PATH']}"
    write_ledger
  end

  def teardown
    ENV.update(@old)
    FileUtils.rm_rf(@home)
  end

  def test_accepts_the_exact_form_with_a_ticked_option
    path = transcript(ticked: LABEL)

    assert_nil(reason(EXACT, path))
    assert_nil(reason("cd #{@repo} && #{EXACT}", path, directory: @home))
    assert_nil(reason("cd app && #{EXACT}", path, directory: @home))
    assert_nil(reason("  cd ~/app && ~/bin/ship --approved-head #{HEAD}\n", path, directory: "/"))
  end

  def test_accepts_a_ticked_option_among_several
    path = transcript(ticked: "#{OTHER_LABEL}, #{LABEL}", options: [ LABEL, OTHER_LABEL ])

    assert_nil(reason(EXACT, path))
  end

  def test_refuses_token_in_hc_send_report
    path = write_transcript([ user_text("Ready: #{LABEL} #{HEAD}") ])

    assert_match(/no ticked option/, reason(EXACT, path))
  end

  def test_refuses_token_in_bash_stdout
    path = write_transcript([ tool_result("toolu_9", "#{LABEL}\n") ])

    assert_match(/no ticked option/, reason(EXACT, path))
  end

  def test_refuses_token_in_compaction_summary
    summary = { "type" => "user", "isCompactSummary" => true,
                "message" => { "role" => "user", "content" => "Summary: Etienne ticked #{LABEL}" } }
    path = write_transcript([ summary ])

    assert_match(/no ticked option/, reason(EXACT, path))
  end

  def test_refuses_token_in_question_text
    path = write_transcript(ask_entries(question: "Merge? #{LABEL}", options: [ NONE ], answer: NONE))

    assert_match(/no ticked option/, reason(EXACT, path))
  end

  def test_refuses_token_in_other_text
    path = write_transcript(ask_entries(options: [ LABEL, NONE ], answer: "I think #{LABEL} is fine"))

    assert_match(/no ticked option/, reason(EXACT, path))
  end

  def test_refuses_cancelled_question
    path = write_transcript(ask_entries(options: [ LABEL, NONE ], answer: LABEL, error: true))

    assert_match(/no ticked option/, reason(EXACT, path))
  end

  def test_refuses_the_exact_form_without_a_ticked_option_or_with_a_moved_head
    assert_match(/no ticked option/, reason(EXACT, transcript(ticked: NONE)))
    assert_match(/no ticked option/, reason("#{SHIP} --approved-head #{'c' * 40}", transcript(ticked: LABEL)))
  end

  def test_passes_the_deliver_form_on_a_campaign_branch
    assert_nil(reason("ship --no-merge", nil))
    assert_nil(reason("cd app && ~/bin/ship --no-merge", nil, directory: @home))
    assert_nil(reason("#{SHIP} --no-merge", nil))
  end

  def test_refuses_anything_more_than_the_deliver_form
    [ "ship --no-merge --approved-head #{HEAD}", "ship --no-merge; ship", "ship --no-merge && gh pr merge 7",
      "ship --no-merge 2>&1 | tail -20" ].each do |command|
      assert_match(/campaign/, reason(command, transcript(ticked: LABEL)), command)
    end
  end

  def test_the_refusal_names_both_exact_forms
    refusal = reason("ship --no-merge | tail", nil)

    assert_includes(refusal, "[cd <path> && ]<path>/ship --approved-head <sha40>")
    assert_includes(refusal, "[cd <path> && ][<path>/]ship --no-merge")
  end

  def test_refuses_a_merge_that_names_an_open_campaign_repository_anywhere
    commands = [ "gh pr merge -R eirvandelden/clocky 12", "gh pr merge 12 --repo=EirVandelden/Clocky --squash",
                 "curl -X PUT https://api.github.com/repos/eirvandelden/clocky/pulls/12/merge",
                 "gh pr merge 7 -R eirvandelden/clocky; echo ok", "(gh pr merge 7 -R eirvandelden/clocky)",
                 "gh pr merge 7 --repo eirvandelden/clocky|cat", "gh pr merge 7 -R https://github.com/eirvandelden/clocky;",
                 "GH_REPO=eirvandelden/clocky gh pr merge 7", "env GH_REPO=eirvandelden/clocky gh pr merge 7 --merge",
                 "export GH_REPO=eirvandelden/clocky && gh pr merge 7",
                 "GH_REPO=eirvandelden/clocky gh api -X PUT repos/{owner}/{repo}/pulls/7/merge" ]
    write_ledger(slug: "release", name: "eirvandelden/clocky", status: "ready")
    commands.each { |command| assert_match(%r{eirvandelden/clocky}i, reason(command, nil, directory: "/"), command) }

    write_ledger(slug: "release", name: "eirvandelden/clocky", status: "merged")
    commands.each { |command| assert_nil(reason(command, nil, directory: "/"), command) }
  end

  def test_refuses_a_merge_in_a_repository_named_by_an_inherited_gh_repo
    write_ledger(slug: "release", name: "eirvandelden/clocky", status: "ready")
    ENV["GH_REPO"] = "eirvandelden/clocky"

    assert_match(%r{eirvandelden/clocky}, reason("gh pr merge 7", nil, directory: "/"))
    assert_match(%r{eirvandelden/clocky}, reason("gh api -X PUT repos/{owner}/{repo}/pulls/7/merge", nil, directory: "/"))
    assert_nil(reason("gh pr view 7", nil, directory: "/"))
  ensure
    ENV.delete("GH_REPO")
  end

  def test_refuses_a_merge_that_names_an_open_campaign_repository_by_url
    commands = [ "gh pr merge https://github.com/eirvandelden/dots/pull/7 --merge",
                 "gh pr merge --repo https://github.com/eirvandelden/dots 7 --merge",
                 "gh pr merge github.com/EirVandelden/Dots.git/pull/7", "gh pr merge 7 -R GITHUB.COM/eirvandelden/dots",
                 "gh pr merge https://GitHub.com/eirvandelden/dots/pull/7" ]
    write_ledger(slug: "release", name: "eirvandelden/dots", status: "ready")
    commands.each { |command| assert_match(%r{eirvandelden/dots}i, reason(command, nil, directory: "/"), command) }

    write_ledger(slug: "release", name: "eirvandelden/dots", status: "merged")
    commands.each { |command| assert_nil(reason(command, nil, directory: "/"), command) }
  end

  def test_refuses_a_missing_transcript
    assert_match(/no transcript/, reason(EXACT, nil))
    assert_match(/no transcript/, reason(EXACT, File.join(@home, "absent.jsonl")))
  end

  # Every bypass of review rounds 1 to 5: each names ship or gh pr merge outside the exact form.
  def test_refuses_every_other_form_on_a_campaign_branch
    path = transcript(ticked: LABEL)
    [ "ship", "ship --approved-head #{HEAD}", "#{SHIP} --approved-head abc1234", "#{SHIP} --approved-head=#{HEAD}",
      "ruby #{SHIP} --approved-head #{HEAD}", "ruby -I lib #{SHIP} --approved-head #{HEAD}", "bash ship",
      "sudo ship --approved-head #{HEAD}", "timeout 60 ruby #{SHIP} --approved-head #{HEAD}",
      "( #{EXACT} )", "{ ship --approved-head #{HEAD}; }", "if ship --approved-head #{HEAD}; then :; fi",
      "! ship --approved-head #{HEAD}", "sh -c 'ship --approved-head #{HEAD}'", "dash -c '#{EXACT}'",
      "ksh -c '#{EXACT}'", "LESSOPEN='|#{SHIP} --approved-head #{HEAD} %s' less x",
      "echo \"$(#{EXACT})\"", "test -n \"`ship --approved-head #{HEAD}`\"", "\"/tmp/a b/ship\" --approved-head #{HEAD}",
      "#{EXACT} && echo done", "cat x&&#{EXACT}", "echo ship | sh", "eval '#{EXACT}'", "git diff -- #{SHIP}",
      "gh pr merge 7 --merge", "gh pr merge 5 && cd /tmp", "gh api -X PUT repos/eirvandelden/app/pulls/7/merge" ].each do |command|
      assert_match(/campaign/, reason(command, path), command)
    end
  end

  def test_checks_every_directory_a_command_may_run_in
    path = transcript(ticked: LABEL)

    assert_match(/campaign/, reason("cd app && sh -c 'ship --approved-head #{HEAD}' && cd /tmp", path, directory: @home))
    assert_match(/campaign/, reason("cd /tmp && cd #{@repo} && ship", nil, directory: @home))
    assert_match(/campaign/, reason("cd app && #{EXACT}; cd /tmp && #{EXACT}", path, directory: @home))
  end

  def test_refuses_an_unresolved_cd_target_while_a_campaign_exists
    [ "cd \"$REPO\" && #{EXACT}", "cd $(pwd) && ship", "cd `pwd` && ship" ].each do |command|
      assert_match(/cannot tell/, reason(command, transcript(ticked: LABEL), directory: @home), command)
    end
  end

  def test_passes_everything_without_a_campaign
    FileUtils.rm_rf(File.join(@home, ".agents/campaigns"))

    [ "ship", "cd $REPO && ship", EXACT, "gh pr merge 7" ].each { |command| assert_nil(reason(command, nil), command) }
  end

  def test_leaves_other_branches_and_words_alone
    assert_nil(reason("git commit -m 'relationship'", nil))
    assert_nil(reason("echo shipping && git log --oneline", nil))
    Open3.capture2e("git", "-C", @repo, "checkout", "-q", "-b", "other")

    [ "ship", "gh pr merge 7", EXACT, "cd /tmp && ship" ].each { |command| assert_nil(reason(command, nil), command) }
  end

  private

  def reason(command, transcript_path, directory: @repo)
    MergeApproval.reason(command, transcript_path, directory: directory)
  end

  def write_ledger(slug: SLUG, name: "eirvandelden/app", status: "ready")
    folder = File.join(@home, ".agents/campaigns", slug)
    FileUtils.mkdir_p(folder)
    entries = [ { "name" => name, "status" => status } ]
    File.write(File.join(folder, "ledger.json"), JSON.generate("slug" => slug, "entries" => entries))
  end

  def transcript(ticked:, options: [ LABEL, NONE ])
    write_transcript(ask_entries(options: options, answer: ticked))
  end

  def write_transcript(entries)
    path = File.join(@home, "transcript.jsonl")
    File.write(path, "#{entries.map { |entry| JSON.generate(entry) }.join("\n")}\n")
    path
  end

  # The shape of a real session: the tool_use in an assistant message, the tool_result in a user
  # message with the structured answers under toolUseResult.
  def ask_entries(options:, answer:, question: QUESTION, error: false)
    [ ask_use(question, options), ask_result(question, answer, error) ]
  end

  def ask_use(question, options)
    asked = { "question" => question, "header" => "Merge", "multiSelect" => true,
              "options" => options.map { |label| { "label" => label, "description" => "d" } } }
    block = { "type" => "tool_use", "id" => "toolu_1", "name" => "AskUserQuestion", "input" => { "questions" => [ asked ] } }
    { "type" => "assistant", "message" => { "role" => "assistant", "content" => [ block ] } }
  end

  def ask_result(question, answer, error)
    text = "Your questions have been answered: \"#{question}\"=\"#{answer}\"."
    block = { "type" => "tool_result", "tool_use_id" => "toolu_1", "content" => text, "is_error" => error }
    { "type" => "user", "message" => { "role" => "user", "content" => [ block ] },
      "toolUseResult" => error ? "Error: rejected" : { "answers" => { question => answer } } }
  end

  def user_text(text) = { "type" => "user", "message" => { "role" => "user", "content" => text } }

  def tool_result(id, text)
    block = { "type" => "tool_result", "tool_use_id" => id, "content" => text }
    { "type" => "user", "message" => { "role" => "user", "content" => [ block ] }, "toolUseResult" => { "stdout" => text } }
  end
end
