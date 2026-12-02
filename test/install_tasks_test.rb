#!/usr/bin/env ruby
require "minitest/autorun"
require_relative "isolated_git"

# install.sh exits on a task it cannot find, so every task it runs must exist and be executable.
class InstallTasksTest < Minitest::Test
  ROOT = File.expand_path("..", __dir__)

  def test_every_task_install_sh_runs_exists_and_is_executable
    tasks = File.read(File.join(ROOT, "install.sh")).scan(/run_task "([^"]+)"/).flatten

    refute_empty(tasks)
    tasks.each do |task|
      path = File.join(ROOT, "install/tasks", task)
      assert_path_exists(path, task)
      assert_predicate(File.stat(path), :executable?, task)
    end
  end
end
