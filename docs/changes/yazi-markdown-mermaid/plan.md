# Plan: yazi markdown wraps and shows Mermaid diagrams

Author: Claude. Status: accepted (2026-12-15). Type: bugfix. Delivery: step-by-step.

## Problem

The yazi opener for markdown runs `glow -p -w 0 %s1`. In glow, `-w 0` turns word wrap off, and `LESS=-S` then chops every long line at the pane edge. Glow also has no Mermaid support and no plugin system, so a Mermaid fence shows as raw source.

## Proposed outcome

Opening a `.md` file in yazi shows it in glow, wrapped at glow's configured width, with each Mermaid fence drawn as Unicode text. A second opener shows the file in the browser with real Mermaid diagrams.

## Affected users and systems

Etienne, in yazi (`; f`, `; shift-f`) on macOS and on SteamOS.

## Constraints

- `beautiful-mermaid` is already in `packages.conf` `NPM_PACKAGES`; Etienne asked Claude to install it on this machine (done: `npm install -g beautiful-mermaid`).
- No new local dependency. The browser page loads marked, mermaid and github-markdown-css from jsDelivr, pinned to a major version.
- No stow step: the scripts live in `yazi/.config/yazi/bin/`, inside the folded `~/.config/yazi` link.

## In scope

- Remove `-w 0` from the glow opener.
- `markdown-read`: Mermaid fences to text through `mermaid-show --markdown`, then `glow -p -`. When `mermaid-show` fails, it falls back to plain `glow -p <file>`.
- `markdown-browse`: writes an HTML page for the file to a temporary folder and opens it with `open` (macOS) or `xdg-open` (other).
- yazi opener `markdown` with both entries; Enter uses the first.

## Out of scope

- Images in the terminal (`mermaid-show --image`).
- Changing glow's `width` in `glow.yml`.

## Acceptance criteria

- A paragraph longer than the pane wraps in yazi's markdown view.
- A Mermaid flowchart shows as a box drawing in yazi's markdown view.
- With `mermaid-show` failing, the file still opens in glow, unchanged.
- "Open in browser" from yazi's open menu shows the rendered file with the diagram drawn.

## Decisions

- Etienne chose both renderers, with the fallback (2026-12-15).
- Scripts go in the yazi config folder, so they work without a restow.

## Design

### Signatures

- `markdown-read <file>` (sh): exit status of glow.
- `markdown-browse <file>` (Ruby): `MarkdownBrowse.new(argv, opener:, tmp:).run -> Integer`; `#page(markdown, path) -> String`.

### Invariants

- The markdown source reaches the page as a JSON string with every `<` escaped as `\u003c`, so neither `</script` nor `<!--` in the file can change how the script tag parses.
- Each page goes in a new folder that only its owner can open.
- `markdown-read` never shows `mermaid-show`'s error text in place of the file.

### Alternatives

- Pandoc or grip for the browser page: rejected, a new local dependency.
- A shell one-liner in `yazi.toml`: rejected, a pipeline's status is glow's, so a fallback cannot see the `mermaid-show` failure.

## Files that change

- `yazi/.config/yazi/yazi.toml`
- `yazi/.config/yazi/bin/markdown-read` (new)
- `yazi/.config/yazi/bin/markdown-browse` (new)
- `test/yazi_column_test.rb` (opener assertion)
- `test/yazi_markdown_test.rb` (new)

## Order of work

1. Regression test: the opener assertion expects no `-w 0`; it fails.
2. Fix the opener; add `markdown-read` with tests.
3. Add `markdown-browse` with tests.

## Proof

- `test/yazi_column_test.rb`: the shared config opens markdown through `markdown-read`, with no `-w 0`.
- `test/yazi_markdown_test.rb`: `markdown-read` pipes rendered markdown into glow; falls back to the file when `mermaid-show` fails. `markdown-browse` writes a page holding the escaped source and the pinned scripts, and calls the opener with it.
- Manual: open a long-line file and a Mermaid file in yazi.
