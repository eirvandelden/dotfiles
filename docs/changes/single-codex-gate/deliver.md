# Delivery account: single-codex-gate

## Behaviour delivered

- One Codex field gates all Codex use in an autonomous delivery. The header field is `Codex: yes|no`; the legacy `Codex review:` reads the same; a missing field or disagreeing values mean no.
- The plan interview's delivery question offers three options: step-by-step, autonomous with Codex, autonomous without Codex. The interview never asks about Codex again.
- The plan critique runs with Codex (`codex exec -m gpt-6.1-sol -c model_reasoning_effort=medium`) only when the Codex field is yes; otherwise a fresh Claude (`claude -p --model opus --permission-mode plan`) critiques the plan.
- `delivery-preflight` checks the Codex login only with `--needs codex`; `start-delivery` passes it only when the Codex field is yes. Without it the preflight reports Codex as n/a and never starts `codex`.
- The review runs a Codex round only when the Codex field is yes; Claude always reviews.
- `PlanMetadata` reads every header field from one list, so a `Codex:` line no longer hides `Delivery: autonomous` from `commit-plan` (the critique-check bypass is closed).
- `hand-off-plan.sh plan --auto`, in herdr and herdr-app, requires `--codex yes|no` and refuses `--codex` anywhere else; a forgotten slug is named first.
- The Interrogate step offers a second-model critique only for step-by-step plans.

## Evidence

- `regression-tests-red-before-fix`: the seven changed test files failed against the pre-fix tree 897cfd4d (29 failures/errors, including the commit-plan bypass); each review-fix test was red before its fix; all green on the branch.
- `codex-field-parsing`: seven headers (Codex line before Delivery, inline Codex, legacy yes/no, missing, conflicting, new yes) read as accepted and autonomous; `codex?` is true only for the two yes forms.
- `preflight-codex-gate`: without `--needs codex` the preflight prints `n/a codex: the plan records no Codex`; with it, `pass codex: logged in`.
- `hand-off-codex-option`: `implement nosuch --codex yes` refuses with "--codex is valid only with plan --auto."; `plan --auto --codex yes` with the slug forgotten refuses with "looks like an option".

## Check results

- `bin/test`: 129 files, 0 failed (on e3cdb3fa). One earlier parallel run hit an unrelated timing flake in `finish_retire_test`; it passed alone and in every later full run.
- `rubocop`: 10 changed Ruby files, no offenses. `shellcheck -S warning`: both hand-off scripts clean. `no-hardwrap`: clean.
- Delivery preflight: no blockers.

## Review outcome

- Plan critique (Codex, round 1): three findings, all fixed before acceptance.
- Code review: Codex rounds 1, 3 and 5 had no findings. Claude round 2 had five findings (two Important, three Nit), all fixed in 784e6979. Claude round 4 had two Nits, fixed in e3cdb3fa. Claude round 6 had no findings.

## Limitations

- The behaviour reaches agents only after merge: the installed skills are stow links to the main checkout.
- The no-Codex critique and review paths are agent instructions pinned by contract tests; no autonomous delivery has yet run end to end with `Codex: no`.
- The herdr TUI `plan --auto` refusal without `--codex` is proven by the worker-script tests, not by hand inside herdr.
- `lefthook run pre-commit --all-files` reports failures in files this change does not touch; CI on main is green.
