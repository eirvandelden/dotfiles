# Plan: mobile tooling test reads the MobileBuildMCP env subtable

Author: Claude. Status: accepted (2026-12-16). Type: bugfix. Delivery: step-by-step.

## Problem

CI is red on main: `MobileToolingTest#test_both_registrations_disable_sentry_telemetry` fails. `codex/.codex/config.toml` sets `MOBILEBUILDMCP_SENTRY_DISABLED = "true"` in a `[mcp_servers.MobileBuildMCP.env]` subtable, but the test's `codex_block` stops at the next line that starts with `[`, so it never sees that subtable.

## Proposed outcome

`codex_block` holds the `[mcp_servers.MobileBuildMCP]` table and its `[mcp_servers.MobileBuildMCP.*]` subtables, and the test passes against the current config.

## In scope

- `codex_block` in `test/mobile_tooling_test.rb`.

## Out of scope

- `codex/.codex/config.toml`: it is correct.

## Acceptance criteria

- `ruby test/mobile_tooling_test.rb` passes.
- The Sentry check still fails when the env line is removed from the config.

## Decisions

- Etienne accepted the one-line plan (2026-12-16).

## Files that change

- `test/mobile_tooling_test.rb`

## Proof

- `test/mobile_tooling_test.rb` is the failing test that goes green; a manual run against a config without the env line confirms it still fails then.
