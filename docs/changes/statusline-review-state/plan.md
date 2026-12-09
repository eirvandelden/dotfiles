# Plan: Status line shows the pull request's review state

Author: Etienne van Delden de la Haije. Status: accepted (2026-12-08). Type: bugfix. Delivery: autonomous. Codex: no.

Reproduction: committed

## Problem

After `deliver` opens the pull request and removes the change folder, the Claude Code status line shows `🎉 shipped`. The label and the confetti emoji say the change is merged. It is not: the pull request is open and waits on review. The status line cannot tell a draft, a pull request that waits on review, an approved one and one with requested changes apart.

## Proposed outcome

After delivery, the status line names the pull request's review state, from the `pr.review_state` field Claude Code sends: `📝 drafted`, `👀 pending review`, `✅ approved` or `🔁 changes requested`. No label says "shipped" for an unmerged pull request.

Expected sequence in autonomous delivery: `deliver` opens a draft (`📝 drafted`), the coordinator marks it ready (`👀 pending review`), and a review moves it to `✅ approved` or `🔁 changes requested`. `📝 drafted` is usually brief.

## Affected users and systems

- Etienne, in every Claude Code session whose branch has an open pull request and no change folder.
- `claude/.claude/statusline-command.rb` and its test `claude/.claude/test/statusline_command_test.rb`.

## Constraints

- Claude Code's status-line input (https://code.claude.com/docs/en/statusline) holds `pr.number`, `pr.url`, `pr.review_state` (`approved`, `pending`, `changes_requested`, `draft`) and `pr.kind`. `review_state` may be absent even when `pr` is present.
- Claude Code removes `pr` once the pull request merges or closes, so no merged state can be shown.
- No new dependencies. No permissions under playbook rules 8, 9, 11, 12 or 13 are needed.

## In scope

- Replace `🎉 shipped` with a label per review state.
- Rename `ChangeFolder.shipped?` to `ChangeFolder.delivered?`.
- Rename and update the three `shipped` tests; add tests for each state and the fallback.

## Out of scope

- A merged or closed state: the input has no such data.
- Labels for the stages before delivery (`interviewing`, `scheming`, `hammering`, `sleuthing`).
- The GitLab `pr.kind` field: `review_state` already carries the mapped state for a merge request.
- Any other status-line segment (last reply time, pull request URL).

## Acceptance criteria

- A branch with no change folder and an open draft pull request shows `📝 drafted | <pr url>`.
- A branch with no change folder and a pull request that waits on review shows `👀 pending review | <pr url>`.
- A branch with no change folder and an approved pull request shows `✅ approved | <pr url>`.
- A branch with no change folder and a pull request with requested changes shows `🔁 changes requested | <pr url>`.
- A branch with no change folder and a pull request without a review state, or with an unknown one, shows `👀 pending review | <pr url>`.
- A branch with a readable change folder shows its stage label, whatever the pull request's review state.
- A branch whose change folder is unreadable shows no label, whatever the pull request's review state.
- No input makes the status line show `🎉 shipped`.

## Decisions

- Rename the state and change the emoji: the pull request is open and waits on review, not merged — the confetti and "shipped" say merged.
- Rename code and tests too (`shipped?` to `delivered?`, `test_shows_shipped_...`) — names match behaviour.
- Vary the label by `pr.review_state` — the status bar shows where the review stands.
- Use the plain label set, with "drafted" instead of "draft" and "pending review" instead of "awaiting" — each label says the state outright.
- No merged state — Claude Code removes `pr` once the pull request merges or closes.
- Type bugfix — the "shipped" label misreports the pull request's state; the regression tests come first and fail before the fix.
- Deliver autonomously, without Codex — no reason given.

## Open questions

None.

## Design

### Domain terms

- **Change folder** (glossary): `docs/changes/<slug>/`.
- **Review label** (new, code-local): the status-line label for a delivered change, from `pr.review_state`.

### Diagrams

```mermaid
classDiagram
  class StatuslineCommand {
    REVIEW_LABELS
    render(json_input, today) String
    stage_label(current_dir, pr_url, review_state) String?
    review_label(review_state) String
  }
  class ChangeFolder {
    delivered?(current_dir) bool
    in(current_dir) ChangeFolder?
    stage_label() String
  }
  StatuslineCommand ..> ChangeFolder
```

### Signatures

`ChangeFolder` — one change folder and the stage its documents show.

```ruby
#: (String current_dir) -> bool
def self.delivered?(current_dir)
```

`StatuslineCommand` — renders the status line from Claude Code's JSON input.

```ruby
REVIEW_LABELS = {
  "draft" => "📝 drafted",
  "pending" => "👀 pending review",
  "approved" => "✅ approved",
  "changes_requested" => "🔁 changes requested"
}.freeze

#: (String? current_dir, String? pr_url, String? review_state) -> String?
def stage_label(current_dir, pr_url, review_state)

#: (String? review_state) -> String
def review_label(review_state)
```

`review_label` returns `REVIEW_LABELS.fetch(review_state, "👀 pending review")`. `render` reads `data.dig("pr", "review_state")` next to `pr.url` and passes both to `stage_label`.

Not checked: the dotfiles repository has no Steepfile.

### Complexity

Not affected: one hash lookup per render.

### Invariants

- A change folder's stage label wins over any review label. Enforced by `stage_label`'s order; test `test_shows_the_stage_label_over_the_review_state`.
- A review label always has a value when `pr.url` is present, `current_dir` is a readable directory and it holds no change folder. Enforced by the `fetch` default; test `test_shows_pending_review_for_an_unknown_review_state`.

### Alternatives

- **Chosen:** a frozen `REVIEW_LABELS` hash with a `fetch` default. One data table, one fallback.
- **Rejected:** a `case` on `review_state`. It works the same with more lines and no table to read at a glance.
- **Rejected:** a single `👀 pending review` label that ignores `review_state`. Etienne chose to show the review state.
- **Rejected:** a merged state. The input has no data for it.

## Design decisions

- An unknown `review_state` value falls back to `👀 pending review`, so a new value from Claude Code never blanks the label.
- A non-object `pr` keeps rendering blank, as `test_is_blank_instead_of_raising_when_pr_or_workspace_is_not_an_object` requires.

## Integration points

- Claude Code's status-line JSON input (`pr.url`, `pr.review_state`).

## Files that change

- `claude/.claude/statusline-command.rb` — `REVIEW_LABELS`, `review_label`, `stage_label` takes `review_state`, `render` reads it, `shipped?` becomes `delivered?`.
- `claude/.claude/test/statusline_command_test.rb` — three renamed tests, new tests per state, fallback and stage-label precedence.

## Order of work

1. Write the new acceptance test `test_shows_pending_review_for_a_pending_pull_request`, which sends `review_state: "pending"`. Run it, watch it fail.
2. Rename the three `shipped` tests to `pending review` with the new expected label (these keep sending no `review_state`); watch them fail.
3. Add the `drafted`, `approved`, `changes requested`, unknown-state and stage-label-precedence tests. Add `review_state: "approved"` to `test_shows_no_label_but_keeps_the_pr_url_when_a_change_file_is_unreadable`. Watch the new-label ones fail.
4. Add the unit tests `test_review_label_maps_each_review_state` and `test_review_label_falls_back_to_pending_review` for `StatuslineCommand.review_label`; watch them fail.
5. Add `REVIEW_LABELS` and `review_label`, pass `review_state` through `render` and `stage_label`, rename `shipped?` to `delivered?`.
6. Run the status-line test, then `bin/test`, then `rubocop` on both files.
7. Run `grep -n -e shipped -e 🎉 claude/.claude/statusline-command.rb claude/.claude/test/statusline_command_test.rb`; it prints nothing.
8. Pipe a sample JSON input into the script for each state and for a missing state. Record the outputs with the `delivery-evidence` script.
9. After `deliver` marks the pull request ready, check the live status bar of a Claude Code session in this worktree shows `👀 pending review`. If the live input lacks `pr.review_state`, say so in the pull request body as a limitation.

## Risks

- Claude Code may send `review_state` values beyond the four documented ones. The fallback covers that.
- Emoji with a variation selector can render at the wrong width in some terminals. All four new emoji are single codepoints without one.

## Proof

- Draft pull request → `claude/.claude/test/statusline_command_test.rb` `test_shows_drafted_for_a_draft_pull_request`
- Waits on review → `claude/.claude/test/statusline_command_test.rb` `test_shows_pending_review_for_a_pending_pull_request`
- No review state → `claude/.claude/test/statusline_command_test.rb` `test_shows_pending_review_when_there_is_no_change_folder_but_a_pr_url`
- Approved → `claude/.claude/test/statusline_command_test.rb` `test_shows_approved_for_an_approved_pull_request`
- Changes requested → `claude/.claude/test/statusline_command_test.rb` `test_shows_changes_requested_when_a_reviewer_asked_for_changes`
- Unknown review state → `claude/.claude/test/statusline_command_test.rb` `test_shows_pending_review_for_an_unknown_review_state`
- Unreadable change folder shows no label → `claude/.claude/test/statusline_command_test.rb` `test_shows_no_label_but_keeps_the_pr_url_when_a_change_file_is_unreadable` (now with `review_state: "approved"`)
- Invariant: a change folder's stage label wins, enforced by `StatuslineCommand.stage_label` → `claude/.claude/test/statusline_command_test.rb` `test_shows_the_stage_label_over_the_review_state`
- Never "shipped" → the renamed `test_shows_pending_review_when_docs_changes_holds_only_plain_files` and `test_shows_pending_review_when_docs_changes_holds_only_a_hidden_directory`, plus check: `grep -n -e shipped -e 🎉 claude/.claude/statusline-command.rb claude/.claude/test/statusline_command_test.rb` prints nothing.
- Live input carries the review state → check: step 9 of `## Order of work`, the status bar of a session in this worktree after the pull request is ready.

Per changed file, the unit tests expected, named as behaviour:
- `claude/.claude/statusline-command.rb`: `test_review_label_maps_each_review_state`, `test_review_label_falls_back_to_pending_review`.

Test setup: the existing `render_in_tmpdir(pr: { url: PR_URL, review_state: ... })` helper and `change_folder` fixture builder; no new setup.

---
Domain skills applied: ruby-style, glossary.

## Critique

### Round 1 (claude)

- No test sends `review_state: "pending"`, so a typo in that key passes → fixed (new test `test_shows_pending_review_for_a_pending_pull_request` is the proof for that criterion)
- Order of work steps 1 and 2 overlap on the same test → fixed (step 1 now writes the new pending-state test; step 2 only renames)
- The `review_label` unit tests appear in no step → fixed (step 4 adds them by name; Proof names them)
- The second invariant ignores the blank results for a missing or unreadable `current_dir` → fixed (invariant now requires a readable `current_dir`)
- `delivered?` claims an event, and `docs/changes` missing also returns true → dismissed: the agreed design names it `delivered?`; its one caller asks only when an open pull request exists, and in this pipeline an open pull request without a change folder is a delivered change
- The "never shipped" grep uses `-r` on one file and skips the test file → fixed (grep both files for `shipped` and `🎉`)
- Step 6 records no evidence for autonomous delivery → fixed (step 8 records the outputs with `delivery-evidence`)
- No step confirms Claude Code sends `pr.review_state` live → fixed (step 9 checks the live status bar after the pull request is ready, and a missing field goes in the pull request body as a limitation)
- The draft state reads as persistent → fixed (Proposed outcome states the expected sequence)
- Precedence is untested for an unreadable change folder with a review state → fixed (new acceptance criterion; the unreadable-file test sends `review_state: "approved"`)
