# Review: prune-stale-fpath-in-zshenv

No `REVIEW.md` or `REVIEW.local.md` at the repository root; the default passes apply (Bugs, Security, Compliance, Design).

## Round 1 — 2026-12-29T12:41Z — ebe6f34d

Checks run:

- Proof 1, live scenario: the inherited `FPATH` names the removed `Cellar/zsh/5.9.2`, and `zsh` on `PATH` resolves to `Cellar/zsh/5.9.3`. With the branch's `.zshenv`, `add-zsh-hook precmd true` prints `ok`. Without it, the same command fails with "function definition file not found".
- Proof 2: with no `FPATH` inherited, `fpath` after `.zshenv` equals zsh's default list, in the same order.
- `bin/test test/editor_test.rb` (the only test that reads a `.zshenv`): 17 runs, 0 failures.

Compliance: acceptance criterion 1 is proven by Proof 1; criterion 2 by Proof 2. Both are manual checks; the change is configuration, so no automated test is required. Only `zsh/.zshenv` changed, as planned. No test was weakened, skipped or deleted.

Security: no finding. Design: no Ruby, no glossary `Avoid:` word.

- [ ] Nit: The restored directory comes from the first `zsh` on `PATH`, not from the running zsh, and assumes the Homebrew layout `<prefix>/share/zsh/functions`. Under `/bin/zsh` the real directory is the versioned `/usr/share/zsh/5.9/functions`, so with a stale `FPATH` and `PATH=/usr/bin:/bin` nothing is restored and `fpath` is empty (checked). Under `/bin/zsh` with Homebrew zsh first on `PATH`, Homebrew's function directory is added to the system zsh. On Arch/SteamOS the functions sit in subdirectories (`functions/Misc`), so the added directory holds none. The plan's invariant ("zsh's own functions directory is in it when `zsh` is on `PATH`") and the comment ("put zsh's own function directory back") overstate this; the Homebrew case the plan targets works. Either narrow the comment and invariant to Homebrew zsh, or record the limitation in the plan's Risks — `zsh/.zshenv:6` → fixed (docs(zsh): state the Homebrew-only reach of the FPATH guard)
- [ ] Nit: Order of work step 2 runs `shellcheck-zsh` through lefthook, but its glob is `*.zsh`, so `zsh/.zshenv` is checked by no linter. The PR body should not list a lint result for this file — `docs/changes/prune-stale-fpath-in-zshenv/plan.md:86` → fixed (docs: plan for prune-stale-fpath-in-zshenv)

## Round 2 — 2026-12-29T13:05Z — 48afb852

Checks run:

- Proof 1, live scenario: the inherited `FPATH` still names the removed `Cellar/zsh/5.9.2`; `zsh` on `PATH` resolves to `Cellar/zsh/5.9.3`. With the branch's `.zshenv`, `add-zsh-hook precmd true` prints `ok`; without it, "function definition file not found". `compinit` and `is-at-least` also load.
- Proof 2: with no `FPATH` inherited, `fpath` after `.zshenv` equals zsh's default list, in the same order. With a missing entry and a duplicate added, the missing entry drops and the first occurrence keeps its place.
- `zsh -n zsh/.zshenv`: syntax OK. No linter covers `.zshenv`, as the plan records.
- `no-hardwrap` markdownlint on `plan.md` and `review.md`: clean.
- `bin/test test/editor_test.rb`: 17 runs, 0 failures.

Round 1 fixes verified: the `.zshenv` comment and the plan's invariant and Risks now state the Homebrew-only reach; Order of work step 2 states that no linter covers the file.

Compliance: both acceptance criteria proven. Only `zsh/.zshenv` and the change folder changed. Security: no finding. Design: no finding.

No new findings.
