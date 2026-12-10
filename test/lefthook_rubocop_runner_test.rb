#!/usr/bin/env ruby
require "minitest/autorun"
require "fileutils"
require "open3"
require "tmpdir"
require "yaml"
require_relative "isolated_git"

# The rubocop jobs run `bundle exec rubocop` when the project bundles RuboCop, so a plugin that is a
# GitHub gem loads, and plain `rubocop` otherwise.
class LefthookRubocopRunnerTest < Minitest::Test
  LOCK_WITH_RUBOCOP = "GEM\n  specs:\n    rubocop (1.93.0)\n"
  LOCK_WITHOUT_RUBOCOP = "GEM\n  specs:\n    rake (13.3.1)\n"

  def setup
    @tmpdir = Dir.mktmpdir
    @bin = File.join(@tmpdir, "bin")
    @project = File.join(@tmpdir, "project")
    @log = File.join(@tmpdir, "calls.log")
    FileUtils.mkdir_p([ @bin, @project ])
    write_recorder("rubocop")
    write_recorder("bundle")
  end

  def teardown
    FileUtils.rm_rf(@tmpdir)
  end

  def test_pre_commit_uses_bundler_when_the_lock_lists_rubocop
    write_lock(LOCK_WITH_RUBOCOP)

    assert_equal "bundle exec rubocop -a --force-exclusion a.rb --parallel", run_job("pre-commit")
  end

  def test_pre_push_uses_bundler_when_the_lock_lists_rubocop
    write_lock(LOCK_WITH_RUBOCOP)

    assert_equal "bundle exec rubocop --force-exclusion a.rb", run_job("pre-push")
  end

  def test_pre_commit_uses_plain_rubocop_without_a_lock
    assert_equal "rubocop -a --force-exclusion a.rb --parallel", run_job("pre-commit")
  end

  def test_pre_push_uses_plain_rubocop_without_a_lock
    assert_equal "rubocop --force-exclusion a.rb", run_job("pre-push")
  end

  def test_pre_commit_uses_plain_rubocop_when_the_lock_omits_it
    write_lock(LOCK_WITHOUT_RUBOCOP)

    assert_equal "rubocop -a --force-exclusion a.rb --parallel", run_job("pre-commit")
  end

  def test_pre_push_uses_plain_rubocop_when_the_lock_omits_it
    write_lock(LOCK_WITHOUT_RUBOCOP)

    assert_equal "rubocop --force-exclusion a.rb", run_job("pre-push")
  end

  def test_both_jobs_choose_the_runner_with_the_same_line
    assert_equal runner_line("pre-commit"), runner_line("pre-push")
  end

  private

  def write_lock(content)
    File.write(File.join(@project, "Gemfile.lock"), content)
  end

  def write_recorder(name)
    path = File.join(@bin, name)
    File.write(path, "#!/bin/sh\necho \"#{name} $*\" >> \"#{@log}\"\n")
    File.chmod(0o755, path)
  end

  # Runs the job's script in the project and returns the one recorded call, minus the fake binary.
  def run_job(hook)
    script = job_script(hook).gsub("{staged_files}", "a.rb").gsub("{files}", "a.rb")
    env = { "PATH" => "#{@bin}:#{ENV.fetch('PATH')}", "GIT_DIR" => "/nonexistent" }
    _out, err, status = Open3.capture3(env, "sh", "-c", script, chdir: @project)
    assert status.success?, err

    File.read(@log).lines.map(&:strip).first
  end

  def runner_line(hook)
    job_script(hook).lines.grep(/runner=/).first
  end

  def job_script(hook)
    config = YAML.safe_load_file(File.expand_path("../lefthook.yml", __dir__), aliases: true)
    config.fetch(hook).fetch("commands").fetch("rubocop").fetch("run")
  end
end
