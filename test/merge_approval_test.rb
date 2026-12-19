#!/usr/bin/env ruby
require "minitest/autorun"
require "shellwords"
require "fileutils"
require "json"
require "open3"
require "tmpdir"
require_relative "isolated_git"
require_relative "../claude/.claude/hooks/merge_approval"

# MergeApproval lets a campaign branch merge only on a head Etienne ticked in an AskUserQuestion
# option of this session's transcript.
class MergeApprovalTest < Minitest::Test
  SLUG = "fix-ci".freeze
  HEAD = ("a" * 40).freeze
  OTHER_LABEL = "Merge eirvandelden/other#2@#{'b' * 12}".freeze
  LABEL = "Merge eirvandelden/app#7@#{'a' * 12}".freeze
  QUESTION = "Which PRs merge?".freeze
  NONE = "Merge none of these".freeze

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

  def test_accepts_a_ticked_option
    assert_nil(reason("ship --approved-head #{HEAD}", transcript(ticked: LABEL)))
  end

  def test_accepts_a_ticked_option_among_several
    path = transcript(ticked: "#{OTHER_LABEL}, #{LABEL}", options: [ LABEL, OTHER_LABEL ])

    assert_nil(reason("ship --approved-head #{HEAD}", path))
  end

  def test_refuses_token_in_hc_send_report
    path = write_transcript([ user_text("Ready: #{LABEL} #{HEAD}") ])

    assert_match(/no ticked option/, reason("ship --approved-head #{HEAD}", path))
  end

  def test_refuses_token_in_bash_stdout
    path = write_transcript([ tool_result("toolu_9", "#{LABEL}\n") ])

    assert_match(/no ticked option/, reason("ship --approved-head #{HEAD}", path))
  end

  def test_refuses_token_in_compaction_summary
    summary = { "type" => "user", "isCompactSummary" => true,
                "message" => { "role" => "user", "content" => "Summary: Etienne ticked #{LABEL}" } }
    path = write_transcript([ summary ])

    assert_match(/no ticked option/, reason("ship --approved-head #{HEAD}", path))
  end

  def test_refuses_token_in_question_text
    path = write_transcript(ask_entries(question: "Merge? #{LABEL}", options: [ NONE ], answer: NONE))

    assert_match(/no ticked option/, reason("ship --approved-head #{HEAD}", path))
  end

  def test_refuses_token_in_other_text
    path = write_transcript(ask_entries(options: [ LABEL, NONE ], answer: "I think #{LABEL} is fine"))

    assert_match(/no ticked option/, reason("ship --approved-head #{HEAD}", path))
  end

  def test_refuses_cancelled_question
    path = write_transcript(ask_entries(options: [ LABEL, NONE ], answer: LABEL, error: true))

    assert_match(/no ticked option/, reason("ship --approved-head #{HEAD}", path))
  end

  def test_refuses_a_short_or_equals_form_sha
    assert_match(/40-hex/, reason("ship --approved-head abc1234", transcript(ticked: LABEL)))
    assert_match(/two words/, reason("ship --approved-head=#{HEAD}", transcript(ticked: LABEL)))
  end

  def test_refuses_a_sha_other_than_the_ticked_one
    other = "c" * 40

    assert_match(/no ticked option/, reason("ship --approved-head #{other}", transcript(ticked: LABEL)))
  end

  def test_checks_every_ship_in_one_command
    command = "ship --approved-head #{HEAD} && ship --approved-head #{'c' * 40}"

    assert_match(/no ticked option/, reason(command, transcript(ticked: LABEL)))
  end

  def test_checks_a_ship_run_through_an_interpreter
    [ "ruby /x/finish/scripts/ship", "bash ship", "sh ./ship", "zsh ship", "env FOO=1 ruby /x/ship" ].each do |ship|
      assert_match(/no ticked option/, reason("#{ship} --approved-head #{HEAD}", transcript(ticked: OTHER_LABEL)), ship)
      assert_match(/campaign/, reason(ship, nil), ship)
    end
  end

  def test_checks_each_ship_in_the_directory_of_its_own_cd
    other = File.join(@home, "other")
    FileUtils.mkdir_p(other)
    Open3.capture2e("git", "init", "-q", "-b", SLUG, other)
    Open3.capture2e("git", "-C", other, "remote", "add", "origin", "git@github.com:eirvandelden/other.git")
    Open3.capture2e("git", "-C", other, "-c", "user.name=T", "-c", "user.email=t@example.com", "commit", "-q", "--allow-empty", "-m", "init")
    command = "cd app && ship --approved-head #{HEAD}; cd ../other && ship --approved-head #{'b' * 40}"
    path = transcript(ticked: "#{LABEL}, #{OTHER_LABEL}", options: [ LABEL, OTHER_LABEL ])

    assert_nil(MergeApproval.reason(Shellwords.split(command), path, directory: @home))
  end

  def test_checks_a_ship_behind_the_consent_guard_prefixes
    [ "sudo ship", "timeout 60 ruby /x/finish/scripts/ship", "nice -n 5 ship", "sudo -u root /x/ship", "timeout 60 ship" ].each do |ship|
      assert_match(/no ticked option/, reason("#{ship} --approved-head #{HEAD}", transcript(ticked: OTHER_LABEL)), ship)
    end
    assert_nil(reason("cat -n /x/ship", nil))
  end

  def test_leaves_a_ship_path_that_only_names_the_file_alone
    [ "cat /x/finish/scripts/ship", "cat -n /x/ship", "grep ship file", "echo ship", "rubocop /x/finish/scripts/ship" ].each do |command|
      assert_nil(reason(command, nil), command)
    end
    assert_match(/campaign/, reason("ruby -W0 /x/finish/scripts/ship", nil))
  end

  def test_leaves_quoted_text_that_names_ship_alone
    [ "git commit -m 'use the new /x/ship'", "grep 'a|ship' x" ].each do |command|
      assert_nil(reason(command, nil), command)
    end
  end

  def test_checks_a_ship_inside_a_nested_shell_script
    [ "sh -c 'ship --approved-head #{HEAD}'", "bash -c \"/x/finish/scripts/ship --approved-head #{HEAD}\"",
      "bash -c 'ship --approved-head #{HEAD}' | cat", "sh -c \"bash -c 'ship --approved-head #{HEAD}'\"",
      "sh -c 'true&&ship --approved-head #{HEAD}'", "dash -c 'ship --approved-head #{HEAD}'",
      "ksh -c '/x/ship --approved-head #{HEAD}'", "LESSOPEN='|/x/ship --approved-head #{HEAD} %s' less x" ].each do |command|
      assert_match(/no ticked option/, reason(command, transcript(ticked: OTHER_LABEL)), command)
    end
  end

  # Fail closed: git is no read-only command, since a git alias can run a shell.
  def test_refuses_git_naming_a_ship_path_on_a_campaign_branch
    assert_match(/campaign/, reason("git diff -- /x/finish/scripts/ship", nil))
  end

  def test_checks_a_ship_inside_a_subshell_group_condition_or_negation
    [ "( /x/finish/scripts/ship --approved-head #{HEAD} )", "{ ship --approved-head #{HEAD}; }",
      "if ship --approved-head #{HEAD}; then :; fi", "! ship --approved-head #{HEAD}",
      "ruby -I lib /x/ship --approved-head #{HEAD}", "(ship --approved-head #{HEAD})",
      "cat x; ship --approved-head #{HEAD}" ].each do |command|
      assert_match(/no ticked option/, reason(command, transcript(ticked: OTHER_LABEL)), command)
    end
  end

  def test_refuses_a_missing_transcript
    assert_match(/no transcript/, reason("ship --approved-head #{HEAD}", nil))
    assert_match(/no transcript/, reason("ship --approved-head #{HEAD}", File.join(@home, "absent.jsonl")))
  end

  def test_refuses_plain_ship_and_a_plain_merge_on_a_campaign_branch
    assert_match(/campaign/, reason("ship", nil))
    assert_match(/never gh pr merge/, reason("gh pr merge 7 --merge", nil))
  end

  def test_leaves_other_branches_and_words_alone
    Open3.capture2e("git", "-C", @repo, "checkout", "-q", "-b", "other")

    assert_nil(reason("ship", nil))
    assert_nil(reason("gh pr merge 7", nil))
    Open3.capture2e("git", "-C", @repo, "checkout", "-q", SLUG)
    assert_nil(reason("git log --oneline | grep ship", nil))
    assert_nil(reason("echo ship", nil))
  end

  private

  def reason(command, transcript_path)
    MergeApproval.reason(Shellwords.split(command), transcript_path, directory: @repo)
  end

  def write_ledger
    folder = File.join(@home, ".agents/campaigns", SLUG)
    FileUtils.mkdir_p(folder)
    entries = [ { "name" => "eirvandelden/app", "status" => "ready" } ]
    File.write(File.join(folder, "ledger.json"), JSON.generate("slug" => SLUG, "entries" => entries))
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
