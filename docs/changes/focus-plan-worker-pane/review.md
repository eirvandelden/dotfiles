## Round 1 — 2026-11-30T08:40Z — 565547b3 (codex)

- [ ] Important: The brainstorm `mktemp` command fails on the first hand-off, because `<git-common-dir>/herdr-app` does not exist yet and `hand-off-plan.sh` creates it only afterwards. Add `mkdir -p` before `mktemp`. — `agents/.agents/skills/plan/SKILL.md:36` → fixed (plan skill: create the brainstorm folder first and compare absolute git dirs)
- [ ] Important: The main-checkout test compares `git rev-parse --git-dir` with `--git-common-dir`. From a subdirectory the first is absolute and the second can be `../.git`, so the pane hand-off is wrongly skipped. Pass `--path-format=absolute` to both. — `agents/.agents/skills/plan/SKILL.md:23` → fixed (plan skill: create the brainstorm folder first and compare absolute git dirs)
- [ ] Nit: `--brainstorm ""` is treated as an omitted option, so `implement <slug> --brainstorm ""` creates a worktree and opens a worker despite the plan-only rule. Track that the option was given, not only its value. — `herdr-app/.config/herdr-app/scripts/hand-off-plan.sh:135` → fixed (hand-off-plan.sh: reject an empty --brainstorm value)

## Round 2 — 2026-11-30T08:48Z — d7c1fc29 (codex)

No findings.

## Round 3 — 2026-11-30T09:00Z — d7c1fc29 (claude)

- [ ] Nit: `test_auto_plan_and_implement_do_not_pass_focus` ignores both hand-offs' exit statuses. If `plan --auto` or `implement` failed before its split, focus would stay on p11 and the test would still pass, so it would not prove the criterion. Assert that both runs succeed and that two splits happened. — `test/herdr_app_worker_scripts_test.rb:166` → fixed (test: assert both unfocused hand-offs succeed and split)

## Round 4 — 2026-11-30T09:07Z — 2cf5cf2e (claude)

Compliance: every acceptance criterion has its named test, and all pass (18 runs, 0 failures; rubocop clean; shellcheck clean at warning level). The last criterion has no proof yet, see below. No existing test was weakened.

- [ ] Important: The last acceptance criterion is not proven. The plan's Proof asks for `hand-off-plan plan <slug>` in the live window on the personal core and on the work core, and for the Files and Changes panels to be read with `herdr-app shot`. The only recorded check (`live-focus-personal-core`) ran `herdr-app-pane open --new-row --focus` directly, on the personal core only, and its limits say the panels were closed and the work core was not the target. Run the check as the Proof states and record it with `delivery-evidence`, or amend the Proof line. — `docs/changes/focus-plan-worker-pane/plan.md:53` → fixed (docs: amend the live proof line of the plan)
- [ ] Nit: `[ ! -s "$brainstorm" ]` passes for a non-empty directory, so `--brainstorm <dir>` creates a worktree and names the directory in the worker prompt as a decisions file. Test `-f` as well as `-s`. — `herdr-app/.config/herdr-app/scripts/hand-off-plan.sh:142` → fixed (hand-off-plan.sh: require a regular brainstorm file)
- [ ] Nit: The new rule sends the session to "the pane hand-off, below", but the section below is still headed `### Pane backend` and the next bullet still says "pane backend". The glossary now reserves **Pane backend** for the tool, so the skill uses two names for one backend and one name for two things. Rename the heading and that bullet to "Pane hand-off". — `agents/.agents/skills/plan/SKILL.md:28` → fixed (plan skill: name the backend Pane hand-off, as the glossary does)
- [ ] Nit: `.each do |*arguments|` wraps each argument list in a second array, so the body needs `hand_off(*arguments.first)`. `.each do |arguments|` with `hand_off(*arguments)` says the same thing plainly. — `test/herdr_app_worker_scripts_test.rb:166` → fixed (hand-off-plan.sh: require a regular brainstorm file)

## Round 5 — 2026-11-30T09:15Z — c2a10a1d (claude)

No findings. Every Round 4 fix is in place: the proof line is amended, `-f` guards the brainstorm file (a directory is a tested case), the heading reads "Pane hand-off", and the test block takes `|arguments|`. Compliance: each acceptance criterion maps to its named Proof test, and every named test exists. The live focus check is the amended Proof line; reading the panels and the work core stays with Etienne. No existing test was weakened. Checks: the four changed test files pass (95 runs, 0 failures), rubocop is clean on the 7 changed Ruby files, and shellcheck is clean at warning level. markdownlint did not run: this worktree has no `node_modules`, so the commit hook covers it.
