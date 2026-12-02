#!/usr/bin/env ruby
require "minitest/autorun"
require "json"
require_relative "isolated_git"

# The herdr hooks and rules must stay in the Claude settings and the Codex rules. The literals below are copied
# from the base branch.
class AgentCoexistenceConfigTest < Minitest::Test
  ROOT = File.expand_path("..", __dir__)
  SETTINGS = File.join(ROOT, "claude/.claude/settings.json")
  RULES = File.join(ROOT, "codex/.codex/rules/default.rules")

  HERDR_TITLE = "sh '/Users/etienne.vandelden/.claude/hooks/herdr-claude-session-title.sh'".freeze
  HERDR_STATE = "bash '/Users/etienne.vandelden/.claude/hooks/herdr-agent-state.sh' session".freeze
  # event => [matcher or nil, command]
  HERDR_HOOKS = [
    [ "SessionStart", "*", HERDR_TITLE ],
    [ "SessionStart", "^(startup|resume|clear|compact|fork)$", HERDR_STATE ],
    [ "UserPromptSubmit", nil, HERDR_TITLE ],
    [ "Stop", nil, HERDR_TITLE ]
  ].freeze

  HERDR_RULES = [
    %w[herdr agent list], %w[herdr agent prompt], %w[herdr agent start], %w[herdr pane capture],
    %w[herdr pane list], %w[herdr pane read], %w[herdr pane send-keys], %w[herdr pane split],
    %w[herdr worktree create]
  ].freeze

  def test_settings_keep_every_herdr_hook_command_and_matcher
    HERDR_HOOKS.each do |event, matcher, command|
      entry = hook_entries(event).find { |candidate| candidate[:command] == command && candidate[:matcher] == matcher }

      refute_nil(entry, "#{event} lost its herdr hook #{command} (matcher #{matcher.inspect}): #{hook_entries(event).inspect}")
    end
  end

  def test_claude_hooks_run_no_play_tone_script
    %w[SessionStart Notification Stop].each do |event|
      commands = (JSON.parse(File.read(SETTINGS)).dig("hooks", event) || []).flat_map do |entry|
        entry["hooks"].map { |hook| hook["command"].to_s }
      end

      refute(commands.any? { |command| command.include?("play-tone.sh") }, "#{event}: #{commands.inspect}")
    end
  end

  def test_codex_rules_keep_the_herdr_entries
    rules = File.read(RULES)

    HERDR_RULES.each do |pattern|
      assert_includes(rules, %(prefix_rule(pattern=[#{pattern.map { |word| %("#{word}") }.join(', ')}], decision="allow")), pattern.join(" "))
    end
  end

  private

  def hook_entries(event)
    JSON.parse(File.read(SETTINGS)).dig("hooks", event).flat_map do |entry|
      entry["hooks"].map { |hook| { matcher: entry["matcher"], command: hook["command"].to_s } }
    end
  end
end
