#!/usr/bin/env ruby
require "minitest/autorun"
require "fileutils"
require "tmpdir"
require_relative "isolated_git"
require_relative "../git/.config/git/worktree-tools/lib/worktree_record"

# WorktreeTools::WorktreeRecord: the worktree one herdr-app terminal last made, kept in the git common dir.
class WorktreeRecordTest < Minitest::Test
  Record = WorktreeTools::WorktreeRecord

  def setup
    @common = File.realpath(Dir.mktmpdir("common"))
    @tree = File.realpath(Dir.mktmpdir("tree"))
  end

  def teardown
    FileUtils.rm_rf([ @common, @tree ])
  end

  def test_own_answers_nil_outside_herdr_app
    assert_nil(Record.own(@common, {}))
    assert_nil(Record.own(@common, "HC_TERMINAL_ID" => ""))
  end

  def test_own_uses_default_for_an_empty_hc_session
    Record.own(@common, "HC_TERMINAL_ID" => "t5", "HC_SESSION" => "").write(@tree)

    assert_path_exists(File.join(@common, "herdr-app", "worktree-default.t5"))
  end

  def test_own_keys_the_record_by_core
    Record.own(@common, "HC_TERMINAL_ID" => "t5", "HC_SESSION" => "work").write(@tree)

    assert_path_exists(File.join(@common, "herdr-app", "worktree-work.t5"))
  end

  def test_own_refuses_an_unsafe_terminal_name
    assert_nil(Record.own(@common, "HC_TERMINAL_ID" => "../t5"))
    assert_nil(Record.own(@common, "HC_TERMINAL_ID" => "t5", "HC_SESSION" => "a/b"))
  end

  def test_of_keys_the_record_by_the_core_of_env_and_the_given_terminal
    Record.of(@common, "t7", "HC_TERMINAL_ID" => "t5", "HC_SESSION" => "work").write(@tree)

    assert_path_exists(File.join(@common, "herdr-app", "worktree-work.t7"))
  end

  def test_of_uses_default_without_hc_session
    Record.of(@common, "t7", {}).write(@tree)

    assert_path_exists(File.join(@common, "herdr-app", "worktree-default.t7"))
  end

  def test_of_refuses_an_unsafe_core_or_terminal_name
    assert_nil(Record.of(@common, "../t7", {}))
    assert_nil(Record.of(@common, "t7", "HC_SESSION" => "a/b"))
  end

  def test_write_replaces_the_line
    record = Record.own(@common, "HC_TERMINAL_ID" => "t5")
    other = File.realpath(Dir.mktmpdir("other"))
    record.write(other)
    record.write(@tree)

    assert_equal(@tree, record.worktree)
    assert_equal("#{@tree}\n", File.read(File.join(@common, "herdr-app", "worktree-default.t5")))
  ensure
    FileUtils.rm_rf(other)
  end

  def test_worktree_answers_nil_for_a_gone_directory
    record = Record.own(@common, "HC_TERMINAL_ID" => "t5")
    record.write(@tree)
    FileUtils.rm_rf(@tree)

    assert_nil(record.worktree)
  end

  def test_worktree_answers_nil_without_a_file
    assert_nil(Record.own(@common, "HC_TERMINAL_ID" => "t5").worktree)
  end

  def test_recorded_at_answers_the_mtime
    record = Record.own(@common, "HC_TERMINAL_ID" => "t5")
    assert_nil(record.recorded_at)
    record.write(@tree)

    assert_in_delta(Time.now, record.recorded_at, 5)
  end

  def test_forget_deletes_every_record_naming_the_worktree
    Record.own(@common, "HC_TERMINAL_ID" => "t5").write(@tree)
    Record.own(@common, "HC_TERMINAL_ID" => "t6", "HC_SESSION" => "work").write(@tree)

    assert_equal(2, Record.forget(@common, @tree))
    assert_empty(Dir.glob(File.join(@common, "herdr-app", "worktree-*")))
  end

  def test_forget_leaves_other_records
    other = File.realpath(Dir.mktmpdir("other"))
    Record.own(@common, "HC_TERMINAL_ID" => "t5").write(@tree)
    Record.own(@common, "HC_TERMINAL_ID" => "t6").write(other)

    assert_equal(1, Record.forget(@common, @tree))
    assert_equal(other, Record.own(@common, "HC_TERMINAL_ID" => "t6").worktree)
  ensure
    FileUtils.rm_rf(other)
  end

  def test_forget_answers_zero_without_records
    assert_equal(0, Record.forget(@common, @tree))
  end

  def test_forget_warns_and_goes_on_when_a_record_cannot_be_deleted
    Record.own(@common, "HC_TERMINAL_ID" => "t5").write(@tree)
    folder = File.join(@common, "herdr-app")
    File.chmod(0o555, folder)

    assert_output(nil, /worktree-default\.t5/) { assert_equal(0, Record.forget(@common, @tree)) }
  ensure
    File.chmod(0o755, folder)
  end
end
