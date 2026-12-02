#!/usr/bin/env ruby
require "minitest/autorun"
require "fileutils"
require "open3"
require "tmpdir"
require "yaml"
require_relative "isolated_git"

# herdr-app-issues opens gh-dash on the issues view. Inside a clone with a github.com origin it limits
# every issue section to origin through GH_REPO; anywhere else it opens the fallback layer. gh is a PATH stub
# that logs GH_REPO and its argv.
class HerdrAppIssuesTest < Minitest::Test
  ROOT = File.expand_path("..", __dir__)
  LAUNCHER = File.join(ROOT, "herdr-app/.local/bin/herdr-app-issues")
  LAYERS = File.join(ROOT, "github/.config/gh-dash")

  def setup
    @tmp = Dir.mktmpdir("issues-test")
    @bin = File.join(@tmp, "bin")
    @config_home = File.join(@tmp, "xdg")
    @log = File.join(@tmp, "gh.log")
    FileUtils.mkdir_p([ @bin, @config_home ])
    File.symlink(LAYERS, File.join(@config_home, "gh-dash"))
    write_gh_stub
  end

  def teardown
    FileUtils.rm_rf(@tmp)
  end

  def test_limits_the_pane_to_an_ssh_origin
    [ "git@github.com:eirvandelden/dotfiles.git", "ssh://git@github.com/eirvandelden/dotfiles.git" ].each do |url|
      assert_equal(repo_call("eirvandelden/dotfiles"), launch(repo(origin: url)), url)
    end
  end

  def test_limits_the_pane_to_an_https_origin
    urls = [
      "https://github.com/eirvandelden/dotfiles.git",
      "https://github.com/eirvandelden/dotfiles",
      "https://github.com/eirvandelden/dotfiles/"
    ]
    urls.each do |url|
      assert_equal(repo_call("eirvandelden/dotfiles"), launch(repo(origin: url)), url)
    end
  end

  def test_follows_origin_over_upstream_in_a_fork
    dir = repo(origin: "git@github.com:eirvandelden/project.git", upstream: "git@github.com:other/project.git")

    assert_equal(repo_call("eirvandelden/project"), launch(dir))
  end

  def test_origin_replaces_an_inherited_gh_repo
    dir = repo(origin: "git@github.com:eirvandelden/project.git")

    assert_equal(repo_call("eirvandelden/project"), launch(dir, "GH_REPO" => "other/thing"))
  end

  def test_falls_back_outside_a_repository
    assert_equal(fallback_call, launch(@tmp))
  end

  def test_falls_back_without_an_origin_remote
    assert_equal(fallback_call, launch(repo))
  end

  def test_falls_back_when_origin_is_off_github
    dir = repo(origin: "git@gitlab.com:eirvandelden/project.git", upstream: "git@github.com:other/project.git")

    assert_equal(fallback_call, launch(dir))
  end

  def test_the_fallback_clears_an_inherited_gh_repo
    assert_equal(fallback_call, launch(@tmp, "GH_REPO" => "other/thing"))
  end

  def test_the_repo_layer_lists_open_issues_then_the_stowed_issue_sections
    expected = [ { "title" => "Open issues", "filters" => "is:open" } ] + stowed["issuesSections"]

    assert_equal(expected, layer("issues.yml")["issuesSections"])
    assert_equal("issues", layer("issues.yml")["defaults"]["view"])
  end

  def test_the_repo_layer_leaves_every_issue_section_to_smart_filtering
    filters = layer("issues.yml")["issuesSections"].map { |section| section["filters"] }

    refute_predicate(filters.grep(/repo:/), :any?)
  end

  def test_the_fallback_layer_lists_the_stowed_issue_sections_unfiltered
    fallback = layer("issues-fallback.yml")

    assert_equal("issues", fallback["defaults"]["view"])
    assert_equal(false, fallback["smartFilteringAtLaunch"])
    refute_includes(fallback, "issuesSections")
  end

  def test_both_layers_leave_the_pager_keybindings_and_pr_sections_to_the_stowed_config
    %w[issues.yml issues-fallback.yml].each do |name|
      assert_empty(layer(name).keys & %w[include pager keybindings prSections], name)
    end
  end

  private

  def stowed
    YAML.safe_load_file(File.join(LAYERS, "config.yml"))
  end

  def layer(name)
    YAML.safe_load_file(File.join(LAYERS, name))
  end

  def repo_call(name)
    "GH_REPO=#{name}\ndash --config #{@config_home}/gh-dash/issues.yml\n"
  end

  def fallback_call
    "GH_REPO=unset\ndash --config #{@config_home}/gh-dash/issues-fallback.yml\n"
  end

  def repo(origin: nil, upstream: nil)
    dir = Dir.mktmpdir("clone", @tmp)
    git(dir, "init", "-q")
    git(dir, "remote", "add", "origin", origin) if origin
    git(dir, "remote", "add", "upstream", upstream) if upstream
    dir
  end

  def git(dir, *args)
    _, stderr, status = Open3.capture3("git", "-C", dir, *args)
    assert(status.success?, stderr)
  end

  def launch(dir, extra = {})
    File.delete(@log) if File.exist?(@log)
    env = { "PATH" => "#{@bin}:#{ENV.fetch('PATH')}", "XDG_CONFIG_HOME" => @config_home, "GH_REPO" => nil }.merge(extra)
    _, stderr, status = Open3.capture3(env, LAUNCHER, chdir: dir)
    assert(status.success?, stderr)
    File.read(@log)
  end

  def write_gh_stub
    path = File.join(@bin, "gh")
    File.write(path, <<~SH)
      #!/bin/sh
      echo "GH_REPO=${GH_REPO-unset}" > "#{@log}"
      echo "$*" >> "#{@log}"
    SH
    File.chmod(0o755, path)
  end
end
