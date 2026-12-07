# Review: terminal-font-rendering

## Round 1 — 2026-12-07T14:34:04Z — afc58968

No REVIEW.md or REVIEW.local.md at the repository root; the reviewer's default passes ran. Bugs, Security and Design: nothing found. The diff changes two values in `settings.json`; the file is valid JSON, and no Ruby, signature, glossary or query change exists.

Compliance:

- Regular at 15, loaded without error: `settings.json` holds `font_weight: 400` and `font_size: 15`; the sandbox home `/private/tmp/claude-502/tfr` holds the same file and no `*.error` file.
- Ten rows match in height: evidence `row-pitch`, 21.0 px in both PNGs.
- 80 columns match in width: evidence `column-width`, 797 px in both PNGs.
- MonoLisa, theme, ligatures and bold unchanged: `test/herdr_app_package_test.rb` passes (19 runs, 0 failures); the diff under `herdr-app/` holds only `font_size` and `font_weight`.
- Etienne's eye check: pending at `/finish`; see the finding below.

Out of the diff: `lefthook run pre-commit --all-files` fails in `stylelint` and `shellcheck` (SC2337) on files this branch does not touch. CI on `main` is green, so this is not a CI failure under rule 25.

- [x] Nit: The eye-check screenshot `<git-common-dir>/herdr-app/terminal-font-rendering/herdr-app.png` has the "Welcome to Herdr" dialog over columns ~30–80 of rows 2–10. Only row 1 shows the full sample, so Etienne's by-eye comparison with `terminal-app.png` covers a third of the text. Retake the capture with the dialog closed; the measurements stay valid. — `docs/changes/terminal-font-rendering/plan.md:54` → fixed (retook herdr-app.png with the welcome marked seen in the sandbox; all ten 80-digit rows show unobstructed; no repository file changed)
