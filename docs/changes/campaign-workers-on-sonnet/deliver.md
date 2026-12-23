# Delivery account: campaign-workers-on-sonnet

## Behaviour delivered

- Campaign plan workers run on Sonnet: own-plans workers through the new `hand-off-plan plan <slug> --auto --codex no --campaign`, reference workers through `--reference`, which implies `--campaign`.
- Campaign deliver workers (`hand-off-plan deliver <slug>`) run on Sonnet.
- A campaign plan worker's prompt says "This is campaign work"; the plan skill then runs the fresh Claude critic as `claude -p --model sonnet --permission-mode plan`.
- Non-campaign plan and deliver stages keep Opus; implement keeps Sonnet.
- `--campaign` outside `plan --auto` is refused before any worktree or pane exists.
- The campaign review stays on Opus: `reviewer.md` pins `model: opus`, the review skill's `here` backend dispatches `subagent_type: reviewer` without a `model` parameter, and a campaign deliver worker reviews only through the pane backend (`claude --model opus`).
- The campaign skill, the plan skill, `autonomous-delivery.md`, playbook rule 24 and §7a, and `GLOSSARY.md` ("Campaign worker") state the same models.

## Evidence

- Full suite: `env -u FPATH bin/test -j 2`, 131 files, 0 failed.
- Lint: `lefthook run pre-commit --all-files`, all green.
- Reviewer pin check: a `claude --model sonnet -p` session dispatched the branch's `reviewer` agent; the main session ran `claude-sonnet-5-5`, the reviewer subagent `claude-opus-5-5`.

## Review outcome

- Round 1 (Claude reviewer, Opus): three nits. Two fixed (one merged test covering `--reference --campaign` and `--auto --codex yes --campaign`; the plan skill names the Opus critic a Codex author uses). One dismissed: `test_plan_reference_implies_auto_without_codex` now refutes `--permission-mode` only in the argv before the prompt, because the reference prompt itself holds `--permission-mode plan`; this narrowing is required and is named here.
- Round 2: no findings.

## Limitations

- The `reviewer.md` pin reaches the stowed `~/.claude/agents/` only after merge; a code-root campaign relies on the pane-backend rule until then.
- The coordinator's single critique of a reference plan and a reference campaign's fix-CI chore stay on Opus.
