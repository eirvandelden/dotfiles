# Plan: Move the herdr-app sidebar toggle to `f13 b`

Author: Etienne van Delden de la Haije. Status: accepted (2026-12-16). Type: chore. Delivery: step-by-step.

## Problem

In herdr-app, `f13 shift-b` toggles the sidebar and `f13 b` is free: PR #330 removed the agents-blocked list that the leader `b` opened, and `216faa1f` moved the leader from `;` to F13. Etienne wants the sidebar toggle on the shorter chord.

## Proposed outcome

`f13 b` toggles the sidebar. `f13 shift-b` is unbound.

## Affected users and systems

Etienne, in herdr-app on macOS and SteamOS. The file is `herdr-app/.config/herdr-app/keys.json`, linked live into `~/.config/herdr-app/`.

## Constraints

A configuration change. `test/herdr_app_keys_test.rb` pins the key map, so the change updates that test and adds one for the freed key. The JSON must stay valid.

## In scope

The `global` entry for `layout.toggle:sidebar`: its key moves from `f13 shift-b` to `f13 b`.

## Out of scope

`cmd-b` stays on `layout.toggle:sidebar`. No other binding changes. No docs other than this plan.

## Acceptance criteria

- Pressing F13 then `b` collapses the sidebar, and a second press expands it.
- Pressing F13 then `shift-b` does nothing.

## Flagged concerns

None.

## Decisions

- Swap the two bindings, so agents-blocked keeps a leader chord (Etienne: "switch both usages").
- 2026-12-18, on rebase: PR #330 removed the agent lists, so the leader `b` takes the sidebar toggle and the leader `shift-b` is left free (Etienne: "Free `; shift-b`, sidebar on `; b`"). This replaces the swap.
- 2026-12-19, on rebase: `origin/main` moved the leader from `;` to F13, so the change keeps its intent on the new leader: `f13 b` toggles the sidebar and `f13 shift-b` is free (Etienne: "fix both", on review round 3).

## Open questions

None.

## Design

One key rename in `keys.json`: `f13 shift-b` becomes `f13 b`. No new commands.

## Files that change

- `herdr-app/.config/herdr-app/keys.json`
- `test/herdr_app_keys_test.rb`: its leader map pins `f13 b`, and a freed-keys test keeps `f13 shift-b` unbound.

## Order of work

1. Rename the `f13 shift-b` key to `f13 b`.
2. Validate the JSON with `ruby -rjson -e 'JSON.parse(File.read(ARGV[0]))'`.
3. Check `f13 b` and `f13 shift-b` live in herdr-app after the merge restows the link.

## Risks

Muscle memory for `f13 shift-b` as the sidebar toggle.

## Proof

- JSON parses.
- `f13 b` maps to `layout.toggle:sidebar` and `f13 shift-b` has no binding.
- Manual check in herdr-app for both chords.
