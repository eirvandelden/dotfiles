# Plan: Move the herdr-app sidebar toggle to `; b`

Author: Etienne van Delden de la Haije. Status: accepted (2026-12-16). Type: chore. Delivery: step-by-step.

## Problem

In herdr-app, `; shift-b` toggles the sidebar and `; b` is free: PR #330 removed the agents-blocked list that `; b` opened. Etienne wants the sidebar toggle on the shorter chord.

## Proposed outcome

`; b` toggles the sidebar. `; shift-b` is unbound.

## Affected users and systems

Etienne, in herdr-app on macOS and SteamOS. The file is `herdr-app/.config/herdr-app/keys.json`, linked live into `~/.config/herdr-app/`.

## Constraints

A configuration change. `test/herdr_app_keys_test.rb` pins the key map, so the change updates that test and adds one for the freed key. The JSON must stay valid.

## In scope

The `global` entry for `layout.toggle:sidebar`: its key moves from `; shift-b` to `; b`.

## Out of scope

`cmd-b` stays on `layout.toggle:sidebar`. No other binding changes. No docs other than this plan.

## Acceptance criteria

- Pressing `;` then `b` collapses the sidebar, and a second press expands it.
- Pressing `;` then `shift-b` does nothing.

## Flagged concerns

None.

## Decisions

- Swap the two bindings, so agents-blocked keeps a leader chord (Etienne: "switch both usages").
- 2026-12-18, on rebase: PR #330 removed the agent lists, so `; b` takes the sidebar toggle and `; shift-b` is left free (Etienne: "Free `; shift-b`, sidebar on `; b`"). This replaces the swap.

## Open questions

None.

## Design

One key rename in `keys.json`: `; shift-b` becomes `; b`. No new commands.

## Files that change

- `herdr-app/.config/herdr-app/keys.json`
- `test/herdr_app_keys_test.rb`: its leader map pins `; b`, and a freed-keys test keeps `; shift-b` unbound.

## Order of work

1. Rename the `; shift-b` key to `; b`.
2. Validate the JSON with `ruby -rjson -e 'JSON.parse(File.read(ARGV[0]))'`.
3. Check `; b` and `; shift-b` live in herdr-app after the merge restows the link.

## Risks

Muscle memory for `; shift-b` as the sidebar toggle.

## Proof

- JSON parses.
- `; b` maps to `layout.toggle:sidebar` and `; shift-b` has no binding.
- Manual check in herdr-app for both chords.
