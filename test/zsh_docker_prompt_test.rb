#!/usr/bin/env ruby
require "minitest/autorun"
require "fileutils"
require "open3"
require "tmpdir"
require_relative "isolated_git"

# Pins the behaviour of zsh/.config/zsh/functions/docker.zsh and zsh/.config/zsh/prompt.zsh.
class ZshDockerPromptTest < Minitest::Test
  REPO_ROOT = File.expand_path("..", __dir__)
  DOCKER_ZSH = File.join(REPO_ROOT, "zsh/.config/zsh/functions/docker.zsh")
  PROMPT_ZSH = File.join(REPO_ROOT, "zsh/.config/zsh/prompt.zsh")

  def setup
    @tmpdir = Dir.mktmpdir
    @log = File.join(@tmpdir, "docker.log")
  end

  def teardown
    FileUtils.rm_rf(@tmpdir)
  end

  def test_docker_bash_runs_bash_in_the_chosen_container
    stub_docker("web\ndb\n")
    run_zsh("docker_bash", DOCKER_ZSH, stdin: "2\n")

    assert_equal [ "exec -it db bash" ], invocations.grep(/\Aexec/)
  end

  def test_docker_mysql_runs_mysql_in_the_chosen_container
    stub_docker("web\ndb\n")
    run_zsh("docker_mysql", DOCKER_ZSH, stdin: "1\n")

    assert_equal [ "exec -it web sh -c exec mysql -uroot -p\"$MYSQL_ROOT_PASSWORD\"" ], invocations.grep(/\Aexec/)
  end

  def test_docker_bash_does_nothing_without_containers
    stub_docker("")
    run_zsh("docker_bash", DOCKER_ZSH, stdin: "1\n")

    assert_empty invocations.grep(/\Aexec/)
  end

  def test_docker_mysql_does_nothing_without_containers
    stub_docker("")
    run_zsh("docker_mysql", DOCKER_ZSH, stdin: "1\n")

    assert_empty invocations.grep(/\Aexec/)
  end

  def test_prompt_renders_the_prompt_char
    out, = run_zsh('precmd; print -P -- "$PROMPT"', PROMPT_ZSH)

    assert_includes out, "🐿"
  end

  private

  def stub_docker(ps_output)
    FileUtils.mkdir_p(File.join(@tmpdir, "bin"))
    path = File.join(@tmpdir, "bin/docker")
    File.write(path, <<~SH)
      #!/bin/sh
      if [ "$1" = ps ]; then printf '%b' #{ps_output.inspect}; exit 0; fi
      echo "$*" >> #{@log}
    SH
    File.chmod(0o755, path)
  end

  def invocations
    File.exist?(@log) ? File.readlines(@log, chomp: true) : []
  end

  def run_zsh(command, file, stdin: "")
    env = { "PATH" => "#{@tmpdir}/bin:#{ENV.fetch("PATH")}", "HOME" => @tmpdir }
    Open3.capture3(env, "zsh", "-c", "source #{file}; #{command}", stdin_data: stdin)
  end
end
