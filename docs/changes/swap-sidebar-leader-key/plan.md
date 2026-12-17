# Plan: Swap the sidebar and agents-blocked leader keys

Author: Etienne van Delden de la Haije. Status: accepted (2026-12-16). Type: chore. Delivery: step-by-step.

## Problem

In herdr-app, `; shift-b` toggles the sidebar and `; b` opens the agents-blocked list. Etienne wants the sidebar toggle on the shorter chord.

## Proposed outcome

`; b` toggles the sidebar. `; shift-b` opens the agents-blocked list.

## Affected users and systems

Etienne, in herdr-app on macOS and SteamOS. The file is `herdr-app/.config/herdr-app/keys.json`, linked live into `~/.config/herdr-app/`.

## Constraints

Configuration only, so no tests (playbook rule 3). The JSON must stay valid.

## In scope

The two `global` entries `; b` and `; shift-b`.

## Out of scope

`cmd-b` stays on `layout.toggle:sidebar`. No other binding changes. No docs other than this plan.

## Acceptance criteria

- Pressing `;` then `b` collapses the sidebar, and a second press expands it.
- Pressing `;` then `shift-b` opens the agents-blocked list.

## Flagged concerns

None.

## Decisions

- Swap the two bindings, so agents-blocked keeps a leader chord (Etienne: "switch both usages").

## Open questions

None.

## Design

Two value swaps in `keys.json`. No new commands.

## Files that change

- `herdr-app/.config/herdr-app/keys.json`
- `test/herdr_app_keys_test.rb`: its leader map pins both bindings.
- `GLOSSARY.md`: the Agent list entry names `; b` for the blocked list.

## Order of work

1. Swap the two values.
2. Validate the JSON with `ruby -rjson -e 'JSON.parse(File.read(ARGV[0]))'`.
3. Check `; b` and `; shift-b` live in herdr-app after the merge restows the link.

## Risks

Muscle memory for `; b` as agents-blocked.

## Proof

- JSON parses.
- `; b` maps to `layout.toggle:sidebar` and `; shift-b` maps to `mod.open:agents-blocked`.
- Manual check in herdr-app for both chords.
