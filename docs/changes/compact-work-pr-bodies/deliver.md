# Delivery account: compact-work-pr-bodies

## Behaviour delivered

- On a work repository, `fill-pr-template` asks `ChangeScope` itself and leaves every `## Design` subsection (Domain terms, Diagrams) out of the PR body.
- On a work repository, a PR template with a Why heading gets the Problem there only, and the Summary holds the Proposed outcome. Without a filled Why heading, the Summary keeps Problem and Proposed outcome, so the Problem is never lost.
- The `deliver` skill states the short rule for work bodies written by hand: 1–3 sentences per heading, no diagrams, no domain terms, no implementation bullets, no deliberate-choices list, at most 3 test steps.
- The `finish` skill's work section points agents that edit the body to that rule. Its work ADR step reads the local `plan.md` from the change's worktree (`<main>/.worktrees/<branch>`, folder from `change-folder`), diagrams included, and falls back to the PR body.
- The `plan` skill notes that a work body holds no Design subsection. `GLOSSARY.md` gains **PR template**.
- Personal bodies are byte-identical, pinned by a golden test written against the old script.

## Evidence

- Tests: `bin/test`, 119 files, 0 failed, at 531d4122.
- Lint: rubocop clean on the script and the three test files, at 531d4122; lefthook no-hardwrap clean on every commit.
- Check: `fill-pr-template` run from a scratch work-origin repository with a Summary/Why/Implementation Details/Stakeholders/checkbox template and this change's plan: 988 characters, no Mermaid fence, Problem once; the same run from a personal origin gave 2993 characters with its diagram; a run through a symlink was byte-identical.

## Review

- Round 1 (claude), 31c3ced1: 1 Important (work ADR plan path on prefixed branches) and 2 Nits fixed; 1 Nit (naming `template` in code) dismissed with a reason.
- Round 2 (claude), 531d4122: no findings.
- Plan critique (claude), round 1: 8 findings, all fixed before acceptance.

## Limitations

- Not exercised against the real work PR template, which stays private.
- The deliver rule does not yet link to the general compact-writing rule: compact-work-docs has not merged; whichever change lands second adds the link.
- Work ADRs keep diagrams as an exception; compact-work-docs should list ADRs as one.
