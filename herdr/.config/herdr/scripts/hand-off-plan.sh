#!/usr/bin/env bash
# hand-off-plan.sh <stage> <change-slug> [--auto] [--codex yes|no]
#
# Hands a stage (plan, implement, or deliver) of docs/changes/<change-slug> to a fresh
# Claude worker. The plan and deliver stages open in a pane below the caller, a new row; implement
# opens as the next column of the change's row, right of its last pane (open-column.sh).
# The worktree is created first and the worker starts inside it, already past worktree-first.
# Every stage but implement, once accepted, starts the next one in the chain itself.
# The plan stage runs in plan mode (--permission-mode plan) unless --auto; commit-plan commits plan.md, except on a work repository, where it commits nothing.
# --auto (plan, implement; autonomous delivery on a personal repository): the worker runs the
# skill in its auto mode, never accepts the plan, never starts the next stage
# (the coordinator does), and puts open decisions in its report as "Decision needed:" lines.
# plan --auto requires --codex yes|no: Etienne's one Codex answer. The worker records it as the plan's Codex
# field and runs the critic the plan skill's Auto mode names for it. --codex is refused anywhere else.
# deliver (autonomous delivery) starts the Claude coordinator of the whole delivery; it takes no --auto.

set -euo pipefail

if [ "${HERDR_ENV:-}" != "1" ] || [ -z "${HERDR_PANE_ID:-}" ]; then
  echo "Not running inside a Herdr pane: there is nothing to split, and nobody to report back to." >&2
  exit 1
fi

stage="${1:-}"
slug="${2:-}"
auto=0
codex=""
usage="Usage: hand-off-plan.sh <stage> <change-slug> [--auto] [--codex yes|no]. The only options are --auto and --codex."
shift $(( $# < 2 ? $# : 2 ))
while [ $# -gt 0 ]; do
  case "$1" in
    --auto) auto=1 ;;
    --codex)
      if [ $# -lt 2 ] || { [ "$2" != "yes" ] && [ "$2" != "no" ]; }; then
        echo "--codex takes yes or no. $usage" >&2
        exit 1
      fi
      codex="$2"
      shift
      ;;
    *)
      echo "$usage" >&2
      exit 1
      ;;
  esac
  shift
done

reported_file="that file path"
accepted_then_push="Once the plan is accepted — Etienne approves ExitPlanMode, or says the literal word \"accepted\" \
or \"agreed\" — the skill writes plan.md with Status: accepted and commits it with commit-plan. Then push \
the branch (git push -u origin HEAD). On a work repository commit-plan commits nothing and plan.md stays \
local: skip the push."

case "$stage" in
  plan)
    model="opus"
    ready_word="Plan ready:"
    role_instruction="Invoke the plan skill, here backend, for docs/changes/$slug; there is no \
plan.md yet — the brainstorming interview inside the skill creates it. Interview Etienne one question \
at a time, draft in plan mode, and touch nothing else in this worktree until the plan is accepted."
    acceptance_instruction="$accepted_then_push"
    report_instruction="Then write what plan.md decided and anything Etienne deferred, as \
Markdown to"
    permission_args="--permission-mode plan"
    ;;
  implement)
    model="sonnet"
    ready_word="Handoff done:"
    role_instruction="Invoke the implement skill's here backend for docs/changes/$slug; you are \
already inside the worktree, so no further pane split is needed. It reads \
docs/changes/$slug/plan.md. Done means all tests green, all linters green, and a self-reviewed \
diff."
    acceptance_instruction="Once the skill is done, push the branch (git push -u origin HEAD); if \
the push is refused, say so in your report and never use --no-verify. Then stop there and leave \
the branch for the review pane and the delivery step to send onward."
    report_instruction="Then write what you did, and anything you could not finish, as Markdown \
to"
    ;;
  deliver)
    model="opus"
    ready_word="Delivery done:"
    role_instruction="You are the Claude coordinator of the autonomous delivery of \
docs/changes/$slug; plan.md is accepted and records Delivery: autonomous. Follow the plan \
skill's references/autonomous-delivery.md from its preflight on. Keep your own pane open through every \
stage; pass your own pane id (\$HERDR_PANE_ID in your shell) to every stage you start, never the \
caller's id below; never merge."
    acceptance_instruction=""
    report_instruction="When the delivery ends, write the account file path into"
    reported_file="the account file path"
    ;;
  *)
    echo "Usage: hand-off-plan.sh <stage> <change-slug>. <stage> must be one of \
plan, implement, deliver." >&2
    exit 1
    ;;
esac

permission_args="${permission_args:-}"

if [ "$auto" = 1 ] && [ "$stage" = "deliver" ]; then
  echo "--auto is not valid for the deliver stage: it is always autonomous." >&2
  exit 1
fi

# Autonomous delivery: the skill's auto mode drafts and critiques the plan but never accepts it.
# Etienne accepts, and the coordinator, not the worker, starts the next stage.
auto_instruction=""
if [ "$auto" = 1 ]; then
  auto_instruction=" Put every open decision, one per line, in your report as a line starting \
\"Decision needed:\"; never ask Etienne anything yourself."
  case "$stage" in
    plan)
      permission_args=""
      role_instruction="Invoke the plan skill, here backend, with the auto argument for \
docs/changes/$slug. Draft docs/changes/$slug/plan.md with Status: draft. Record \`Codex: $codex\` in the \
header and run the critic the plan skill's Auto mode names for it, close every finding, and touch \
nothing else in this worktree."
      ;;
    implement)
      role_instruction="Invoke the implement skill's here backend with the auto argument for \
docs/changes/$slug; you are already inside the worktree, so no further pane split is needed. It \
reads docs/changes/$slug/plan.md. Done means all tests green, all linters green, and a \
self-reviewed diff."
      ;;
  esac
  if [ "$stage" != "implement" ]; then
    acceptance_instruction="Leave Status: draft: Etienne reads the closed critique and accepts the plan \
himself. Do not commit plan.md, do not push and do not start the next stage."
  fi
fi

if [ -z "$slug" ]; then
  echo "Usage: hand-off-plan.sh <stage> <change-slug>. The change slug names both the change \
folder and the worktree." >&2
  exit 1
fi

# "plan --auto" with the slug forgotten would otherwise run a non-auto worker on a folder named --auto.
if [[ "$slug" == --* ]]; then
  echo "The change slug \"$slug\" looks like an option: give the slug before --auto." >&2
  exit 1
fi

# The slug checks come first, so a forgotten slug is named before an option that depends on it.
if [ -n "$codex" ] && { [ "$auto" = 0 ] || [ "$stage" != "plan" ]; }; then
  echo "--codex is valid only with plan --auto." >&2
  exit 1
fi
if [ "$auto" = 1 ] && [ "$stage" = "plan" ] && [ -z "$codex" ]; then
  echo "plan --auto requires --codex yes|no: Etienne's answer on Codex for this autonomous delivery." >&2
  exit 1
fi

# The worker starts in its own worktree off the main checkout, not the caller's worktree:
# worktree-first skips itself when it is already inside a linked worktree, which would put a
# second agent on the caller's own branch and directory.
if ! git rev-parse --git-dir >/dev/null 2>&1; then
  echo "Not inside a git repository: the worker has nowhere to create its worktree." >&2
  exit 1
fi

common_git_dir=$(git rev-parse --path-format=absolute --git-common-dir)

# git worktree list's first "worktree <path>" line is the main working tree, except inside a
# submodule, where git prints the submodule's git directory there instead (reproduced with git
# 2.54.0) — from the submodule's own checkout and from any linked worktree of it alike. That git
# directory's core.worktree points back at the submodule checkout, resolved relative to the git
# directory itself, so it works from both.
main_checkout=$(git worktree list --porcelain | awk '/^worktree /{print substr($0,10); exit}')
if [ "$(git -C "$main_checkout" rev-parse --is-inside-work-tree 2>/dev/null)" != "true" ]; then
  submodule_worktree=$(git -C "$main_checkout" config --get core.worktree 2>/dev/null || true)
  if [ -n "$submodule_worktree" ]; then
    main_checkout=$(cd "$main_checkout" && cd "$submodule_worktree" && pwd)
  else
    main_checkout=$(git rev-parse --show-toplevel)
  fi
fi

# Claude runs on the terminal's alternate screen, so the report cannot be read back out of the
# pane. A file in the shared git directory can be: it never shows up in the tree, and it outlives
# the caller's worktree, which the next task's worktree sweep may remove.
report_directory="$common_git_dir/herdr"

if ! mkdir -p "$report_directory"; then
  echo "Cannot create that report directory: the worker would have nowhere to report." >&2
  exit 1
fi

# --no-pane: this script splits the worker's own pane, so worktree-create must not also
# open one, or the worktree ends up with two panes rooted in it.
worktree_tools="${WORKTREE_TOOLS_DIR:-$HOME/.config/git/worktree-tools}"
worker_cwd=$(cd "$main_checkout" && "$worktree_tools/worktree-create" "$slug" --no-pane)

# open-column.sh places the pane and lists it in the row record, which deliver reads to close this
# change's idle stage panes once the PR exists.
scripts_dir=$(dirname "$(realpath "${BASH_SOURCE[0]}")")
placement=""
position="in the next column of its row"
if [ "$stage" = "plan" ] || [ "$stage" = "deliver" ]; then
  placement="--new-row"
  position="in a pane below"
fi
pane=$("$scripts_dir/open-column.sh" "$worker_cwd" --row "$slug" $placement)

# Pane ids are unique for the life of the session, so they make a good name. They also carry
# uppercase letters (w1:pV), which Herdr's agent names may not, hence the lowercasing. Two ids
# differing only in case would collide, and Herdr would refuse the duplicate name outright.
worker="${stage}-${pane//:/-}"
worker=$(printf '%s' "$worker" | tr '[:upper:]' '[:lower:]')

# Pane ids are recycled across sessions, so the file is emptied before the worker can write to it:
# a coordinator must never read a report left by an earlier worker as if it were this one.
report="$report_directory/$worker.md"
: >"$report"

# worktree-pane is the only thing that calls `herdr pane` for a worktree; label reuses that
# instead of renaming the pane here directly.
"$worktree_tools/worktree-pane" label "$worker_cwd" "$pane" >/dev/null

herdr agent start "$worker" --kind claude --pane "$pane" -- --model "$model" $permission_args >/dev/null

intro="You are taking over the $stage stage of docs/changes/$slug, in your own git worktree, \
already created at $worker_cwd. Do not invoke worktree-first, and do not create another worktree."

# The skill's Accept step owns the chain, so the prompt only names the coordinator: the chained
# stage must report to it, not to this pane, which closes itself right after starting that stage.
# implement has no accepted status line to flip, so it is the one stage that chains nowhere.
chain_instruction=""
if [ "$stage" != "implement" ] && [ "$stage" != "deliver" ] && [ "$auto" = 0 ]; then
  chain_instruction=" Your coordinator's pane id is $HERDR_PANE_ID; the skill's Accept step starts \
the next stage with HERDR_PANE_ID set to that id. If starting the next stage fails, do not retry: \
include one line in your own report file, named next, saying so and why."
fi

# Autonomous delivery: the plan session itself coordinates the stages, so its stage panes report
# to it, and the pane that started it hears only the final account. The condition comes before the
# report-and-close steps, so the last instruction the worker reads never closes a coordinator.
plan_branch=""
if [ "$stage" = "plan" ] && [ "$auto" = 0 ]; then
  plan_branch=" If plan.md records Delivery: autonomous, follow the plan skill's \
references/autonomous-delivery.md instead of the chain above and the report steps below. You coordinate that \
delivery yourself: pass your own pane id (\$HERDR_PANE_ID in your shell) to every stage, never the \
coordinator's id above, and keep your pane open after the plan. When the delivery ends, write \
the account file path into $report, send pane $HERDR_PANE_ID the single line Delivery done: \
followed by the account file path, then close your own pane. Unless plan.md records Delivery: \
autonomous, do the following."
fi

# No --wait: the caller hands the work over and carries on.
herdr agent prompt "$worker" "$intro $role_instruction Read the applicable agents.md and \
CLAUDE.md first. $acceptance_instruction$chain_instruction$auto_instruction$plan_branch $report_instruction $report. Then \
report back to the agent that handed this over, with \
herdr agent prompt, sending pane $HERDR_PANE_ID the single line $ready_word followed by $reported_file. \
Quote the path yourself. That call is rejected while the coordinator is blocked on a \
prompt of its own, so if it fails, wait a few seconds and send it again, at most twelve times. \
Whether that report line gets through or not, then run herdr pane close \$HERDR_PANE_ID (your \
own pane's id from your shell, not the coordinator's id above) to close your own pane; the \
report is on disk regardless, so nothing is lost." >/dev/null

echo "Handed the $stage stage of docs/changes/$slug to $worker $position. Its \
report will land in $report."
