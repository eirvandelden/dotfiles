# Plan: markdown in yazi reflows to the pane

Author: Claude. Status: accepted (2026-12-18). Type: bugfix. Delivery: step-by-step.

## Problem

`markdown-read` runs `glow -p` without a width, so glow wraps at `width: 80` from `glow.yml`. The text never follows the pane: it does not fill a zoomed pane, and it does not reflow when the pane resizes on focus or on zoom.

## Proposed outcome

glow renders without wrapping (`-w 0`), and `less` wraps each line to the current pane width at a space. `less` re-wraps on every resize.

## Constraints

- `less` 668 or newer for `--wordwrap` (macOS ships 668).
- `LESS` holds `-S`; this call turns it off with `-+S`.

## In scope

- `yazi/.config/yazi/bin/markdown-read`: both the Mermaid path and the fallback run `glow -p -w 0` with `PAGER='less -R --wordwrap -+S'`.

## Out of scope

- glow's built-in pager (`glow -t`).
- `glow.yml`.

## Acceptance criteria

- In a zoomed pane, a long paragraph fills the pane width.
- Leaving zoom re-wraps the same paragraph to the narrower pane.
- Words are not split across lines.

## Decisions

- Etienne chose reflow by `less` over a fixed width from `stty size` and over `glow -t` (2026-12-18).
- Accepted limitation: a wrapped continuation line starts at column 0, so it loses glow's margin and list indent.

## Files that change

- `yazi/.config/yazi/bin/markdown-read`
- `test/yazi_markdown_test.rb`

## Proof

- `test/yazi_markdown_test.rb`: the glow stub records its arguments and `PAGER`; both paths pass `-p -w 0` and `PAGER=less -R --wordwrap -+S`.
- Manual: open a long markdown file in yazi, zoom and unzoom the pane.
