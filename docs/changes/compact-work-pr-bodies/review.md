# Review

## Round 1 — 2026-12-18T14:41:41Z — 31c3ced1

No `REVIEW.md` or `REVIEW.local.md` at the repository root; the passes follow the reviewer's defaults (`new-repo-setup/references/REVIEW.md`). `bin/test` green (119 files), rubocop and no-hardwrap clean on every touched file. The golden test passes against the pre-change script from `origin/main`, byte for byte; the three work-only fill tests fail there for the right reason. Every acceptance criterion and every `## Proof` test is present; no existing test was weakened.

- [ ] Important: The work ADR step says "the slug is the branch name" and gives `<main>/.worktrees/<slug>/docs/changes/<slug>/plan.md`. `change-folder` strips one leading `<prefix>/` from the branch for the slug, while `worktree-create` names the worktree after the full branch. On a branch like `feature/foo` the plan lives at `<main>/.worktrees/feature/foo/docs/changes/foo/plan.md`, so the agent misses a plan that exists and falls back to the diagram-free PR body, which breaks the acceptance criterion "reads the local plan.md, diagrams included". Name the worktree by the branch and the folder by `change-folder` (run it inside the worktree), and say what path to use when finish runs inside the worktree itself — `agents/.agents/skills/finish/SKILL.md:49` → fixed (Name the work ADR plan path by branch and change-folder)
- [ ] Nit: "puts the Problem under the Why heading only" reads as unconditional; without a Why heading (or with a choice-list Why) the script keeps the Problem in the Summary. Say "when the PR template has a Why heading" — `agents/.agents/skills/deliver/SKILL.md:38` → fixed (Say the work Problem moves to Why only when the PR template has one)
- [ ] Nit: New names use "template" alone, which the glossary now lists under Avoid for **PR template**: the `template:` keyword of `work_change`, `GOLDEN_TEMPLATE`, and `filled_body(template, …)` — `test/deliver_test.rb:545` → dismissed: the script and its tests already name this parameter `template` throughout (fill_template, run_fill, parse_sections callers); renaming only the new names would mix two names for one value, and renaming all is out of scope. The glossary Avoid guards prose, where PR template is now used.
- [ ] Nit: The header comment mixes the old ~80-column wrap with new ~110-column lines, leaving "the Proposed outcome. Every other plan section" as a broken fragment; rewrap the paragraph — `agents/.agents/skills/finish/scripts/fill-pr-template:13` → fixed (Rewrap the fill-pr-template header comment)

## Round 2 — 2026-12-18T14:55:00Z — 531d4122

No `REVIEW.md` or `REVIEW.local.md`; the passes follow the reviewer's defaults. `bin/test` green (119 files, 0 failed); rubocop clean on the script and the three test files; no-hardwrap clean on every touched markdown file. Bugs, Security, Compliance and Design passes run on `origin/main...HEAD` and the round-1 fix commits.

Round 1 verified:
- The work ADR path now names the worktree by the full branch and the folder by `change-folder`, run inside the worktree; `worktree-create` (`git/.config/git/worktree-tools/worktree-create:65`) does name it `.worktrees/<branch>`, and `change-folder` strips one leading prefix, so the text matches both scripts. `test_the_work_adr_step_reads_the_local_plan` pins it.
- The deliver "PR body" text now moves the Problem to Why only when the PR template has a Why heading, matching `filled_body`.
- The `fill-pr-template` header comment is one consistent wrap.
- The dismissed `template` naming nit stays dismissed for the reason given.

No new findings.
