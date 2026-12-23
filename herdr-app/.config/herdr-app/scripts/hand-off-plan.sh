#!/usr/bin/env bash
# hand-off-plan.sh <stage> <change-slug> [--auto] [--codex yes|no] [--brainstorm <file>] [--reference <path>] [--campaign]
#
# Hands a stage (plan, implement or deliver) of docs/changes/<change-slug> to a fresh Claude worker in
# herdr-app. Every stage opens in the change space of the worktree (herdr-app-pane open --row): the plan stage
# makes the space, with the plan agent as its first terminal; implement opens after the last live pane of the
# change's row, in the layout's direction. When herdr-app makes no space, the pane opens beside the coordinator.
# The coordinator is HERDR_APP_COORDINATOR (the dispatcher sets it from COORDINATOR), else this terminal.
# An interactive plan stage (no --auto) asks herdr-app-pane for --focus: its pane holds focus once the agent is
# up, so a `f13 f` or `f13 g` split starts in the worktree. --brainstorm <file> (plan only) names a Markdown file
# of decisions the coordinator already settled; the worker treats them as agreed and interviews only the rest.
# plan --auto requires --codex yes|no: Etienne's one Codex answer. The worker records it as the plan's Codex
# field and runs the critic the plan skill's Auto mode names for it. --codex is refused anywhere else.
# The worktree is created first and the worker starts inside it, already past worktree-first. The prompt
# is claude's first argument, so nothing is typed into the pane afterwards.
# Every stage but implement, once accepted, starts the next one in the chain itself.
# The plan stage runs in plan mode (--permission-mode plan) unless --auto; commit-plan commits plan.md.
# --auto (plan, implement; autonomous delivery on a personal repository): the worker runs the
# skill in its auto mode, never accepts the plan, never starts the next stage
# (the coordinator does), and puts open decisions in its report as "Decision needed:" lines.
# plan <slug> --reference <path> (campaign worker): implies --auto and refuses --codex and --brainstorm. It is the
# one exception to "never accepts the plan": the worker copies the campaign's accepted reference plan, adds
# "## Repository facts", writes Status: accepted with Reference and "Deviations: none", commits it with
# commit-plan and pushes. A deviating plan stays Status: draft with its own critique. It reports "Plan committed:".
# deliver <slug> (campaign worker): needs a committed, accepted, autonomous plan.md on the branch. The worker runs
# autonomous-delivery.md up to "ship --no-merge", never merges, sends "Question: ..." to the coordinator instead of
# asking Etienne, and reports "Ready:" with a report file that holds "Repository:", "PR:" and "Head:" lines.
# Campaign workers run on Sonnet: plan --reference, plan --auto --campaign (the own-plans worker, whose critic is
# then claude -p --model sonnet) and deliver, which is campaign-only today (a future non-campaign deliver stage
# must revisit its model). Every other stage keeps its model, and every review stays on Opus.
# HERDR_APP_CODE_ROOT (a dotfiles checkout) makes the worker start as
# "env HERDR_APP_CODE_ROOT=<root> claude --setting-sources project,local --settings $HERDR_APP_CAMPAIGN_SETTINGS",
# so only that checkout's hooks load, and every script and skill path in the prompt points under the root.

set -euo pipefail

if [ -z "${HC_TERMINAL_ID:-}" ]; then
  echo "Not running inside a herdr-app terminal: there is nothing to split, and nobody to report back to." >&2
  exit 1
fi

coordinator="${HERDR_APP_COORDINATOR:-$HC_TERMINAL_ID}"
scripts_dir=$(dirname "$(realpath "${BASH_SOURCE[0]}")")
# The worker runs this path from its own shell, so the prompt carries it in full.
pane_cli="${HERDR_APP_PANE:-$(cd "$scripts_dir/../../../.local/bin" && pwd -P)/herdr-app-pane}"

stage="${1:-}"
slug="${2:-}"
auto=0
brainstorm=""
brainstorm_given=0
codex=""
reference=""
campaign=0
usage="Usage: hand-off-plan.sh <stage> <change-slug> [--auto] [--codex yes|no] [--brainstorm <file>] [--reference <path>] [--campaign]. The only options are --auto, --codex, --brainstorm, --reference and --campaign."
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
    --brainstorm)
      if [ $# -lt 2 ]; then
        echo "$usage" >&2
        exit 1
      fi
      brainstorm="$2"
      brainstorm_given=1
      shift
      ;;
    --campaign) campaign=1 ;;
    --reference)
      if [ $# -lt 2 ]; then
        echo "$usage" >&2
        exit 1
      fi
      reference="$2"
      shift
      ;;
    *)
      echo "$usage" >&2
      exit 1
      ;;
  esac
  shift
done

# A campaign worker for a repository plan: --reference implies --auto, and the reference plan fixes the Codex field.
if [ -n "$reference" ]; then
  if [ "$stage" != "plan" ]; then
    echo "--reference belongs to the plan stage only." >&2
    exit 1
  fi
  if [ -n "$codex" ]; then
    echo "--reference cannot combine with --codex: the reference plan fixes the Codex field." >&2
    exit 1
  fi
  if [ "$brainstorm_given" = 1 ]; then
    echo "--reference cannot combine with --brainstorm: the reference plan holds the decisions." >&2
    exit 1
  fi
  auto=1
  campaign=1
fi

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
    model="sonnet"
    ready_word="Ready:"
    role_instruction="Follow the plan skill's references/autonomous-delivery.md for docs/changes/$slug, \
as the coordinator of this one repository. The plan is committed and accepted. Run its steps up to and \
including ship --no-merge: implement, review, fixes, deliver, mark the PR ready and wait for green CI. \
Never merge."
    acceptance_instruction="Push only what those steps push, and never use --no-verify."
    report_instruction="Then write what was delivered, the check results and the review outcome, as \
Markdown to"
    ;;
  *)
    echo "Usage: hand-off-plan.sh <stage> <change-slug>. <stage> must be one of \
plan, implement, deliver." >&2
    exit 1
    ;;
esac

if [ "$campaign" = 1 ]; then
  model="sonnet"
fi

permission_args="${permission_args:-}"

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

# Campaign workers. A repository plan copies the accepted reference plan; a deliver worker answers to the
# campaign coordinator and never to Etienne.
campaign_instruction=""
if [ "$stage" = "deliver" ]; then
  campaign_instruction=" You work for a campaign coordinator, terminal $coordinator, and never address \
Etienne. When a step of autonomous-delivery.md says to stop and ask Etienne, run hc send $coordinator with one \
line that starts with \"Question: \" and holds the question, keep your pane open and wait for a message that \
starts with \"Answer:\". The final account of step 8 becomes the report below: stop after ship --no-merge and \
never merge. On this campaign branch, run ship --no-merge as the whole command, without pipes or redirects: \
the consent guard refuses anything added to it. The report file starts with the fixed lines \"Repository: <owner>/<repo>\", \"PR: <number>\" and \
\"Head: <sha40>\", the head from the PR's headRefOid."
fi

if [ "$stage" = "plan" ] && [ "$campaign" = 1 ]; then
  campaign_instruction=" This is campaign work and you run on Sonnet. When the Codex field is no, run the plan \
skill's fresh Claude critic as claude -p --model sonnet --permission-mode plan, never --model opus."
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
if [ "$auto" = 1 ] && [ "$stage" = "plan" ] && [ -z "$codex" ] && [ -z "$reference" ]; then
  echo "plan --auto requires --codex yes|no: Etienne's answer on Codex for this autonomous delivery." >&2
  exit 1
fi

if [ "$campaign" = 1 ] && { [ "$stage" != "plan" ] || [ "$auto" = 0 ]; }; then
  echo "--campaign is valid only with plan --auto: deliver and --reference are campaign workers already." >&2
  exit 1
fi

# The reference plan is checked before any worktree exists. The repository plan links it by its home-relative
# path and the first 12 hex digits of its SHA-256, so a plan committed into a public repository never holds
# an absolute home path.
if [ -n "$reference" ]; then
  reference_file=$(realpath "$reference" 2>/dev/null || true)
  campaigns_dir=$(realpath "$HOME/.agents/campaigns" 2>/dev/null || true)
  case "$reference_file" in
    "$campaigns_dir"/*/reference-plan.md) ;;
    *)
      echo "The reference plan \"$reference\" must be ~/.agents/campaigns/<slug>/reference-plan.md." >&2
      exit 1
      ;;
  esac
  if [ ! -s "$reference_file" ]; then
    echo "The reference plan \"$reference\" is missing or empty." >&2
    exit 1
  fi
  reference_digest=$(shasum -a 256 "$reference_file" | cut -c1-12)
  home_mark='~'
  reference_link="$home_mark/.agents/campaigns/${reference_file#"$campaigns_dir"/}"
  role_instruction="Invoke the plan skill, here backend, with the auto argument for docs/changes/$slug, in \
its --reference exception. The campaign's accepted reference plan is $reference_link, in your home folder. Copy its body and its \
Codex value into docs/changes/$slug/plan.md, and insert a \"## Repository facts\" section just before the \
copied \"## Critique\": the Ruby version, the test and lint commands and the CI workflows of this repository, \
never an absolute home path. Write the header with Status: accepted (today's date), \
Reference: $reference_link @ $reference_digest and Deviations: none."
  acceptance_instruction="Commit plan.md with commit-plan, then push the branch (git push -u origin HEAD). \
If this repository needs a different plan body, leave Status: draft instead, write Deviations: <reason>, \
run your own critique, close every finding, and commit and push nothing."
  report_instruction="Then write what plan.md decided, with the fixed line \"Repository: <owner>/<repo>\" \
first, as Markdown to"
  ready_word="Plan committed:"
fi

# The brainstorm file is checked before any worktree exists, and named by its real path.
brainstorm_instruction=""
if [ "$brainstorm_given" = 1 ]; then
  if [ "$stage" != "plan" ]; then
    echo "--brainstorm belongs to the plan stage only." >&2
    exit 1
  fi
  if [ ! -f "$brainstorm" ] || [ ! -s "$brainstorm" ]; then
    echo "The brainstorm file \"$brainstorm\" is missing, empty or not a regular file." >&2
    exit 1
  fi
  brainstorm=$(realpath "$brainstorm")
  brainstorm_instruction=" Etienne already decided the points in $brainstorm with your coordinator. Read it \
first, treat its Decisions as agreed and do not ask them again; interview only the Open questions and \
anything it leaves out. If you cannot read it, say so in your first message and interview in full."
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
# submodule, where git prints the submodule's git directory there instead. That git directory's
# core.worktree points back at the submodule checkout, resolved relative to the git directory itself.
main_checkout=$(git worktree list --porcelain | awk '/^worktree /{print substr($0,10); exit}')
if [ "$(git -C "$main_checkout" rev-parse --is-inside-work-tree 2>/dev/null)" != "true" ]; then
  submodule_worktree=$(git -C "$main_checkout" config --get core.worktree 2>/dev/null || true)
  if [ -n "$submodule_worktree" ]; then
    main_checkout=$(cd "$main_checkout" && cd "$submodule_worktree" && pwd)
  else
    main_checkout=$(git rev-parse --show-toplevel)
  fi
fi

# A deliver worker starts only on a plan that is committed on the branch, accepted and autonomous. The check
# reads the branch, so a refused hand-off creates no worktree.
if [ "$stage" = "deliver" ]; then
  committed_plan=$(git -C "$main_checkout" show "refs/heads/$slug:docs/changes/$slug/plan.md" 2>/dev/null || true)
  plan_scripts="${HERDR_APP_CODE_ROOT:-$(cd "$scripts_dir/../../../.." && pwd -P)}/agents/.agents/skills/plan/scripts"
  if ! printf '%s' "$committed_plan" | ruby -e "require ARGV[0]; text = \$stdin.read; exit(PlanMetadata.accepted?(text) && PlanMetadata.autonomous?(text) ? 0 : 1)" "$plan_scripts/plan_metadata"; then
    echo "deliver needs an accepted, autonomous docs/changes/$slug/plan.md committed on branch $slug." >&2
    exit 1
  fi
fi

# Claude runs on the terminal's alternate screen, so the report cannot be read back out of the
# pane. A file in the shared git directory can be: it never shows up in the tree, and it outlives
# the caller's worktree, which the next task's worktree sweep may remove.
report_directory="$common_git_dir/herdr-app"

if ! mkdir -p "$report_directory"; then
  echo "Cannot create that report directory: the worker would have nowhere to report." >&2
  exit 1
fi

# --no-space: this script makes the change space with the worker as its first terminal, so worktree-create
# must make neither a pane nor a change space, or the space would start with a login shell.
code_root="${HERDR_APP_CODE_ROOT:-}"
if [ -n "$code_root" ]; then
  worktree_tools="${WORKTREE_TOOLS_DIR:-$code_root/git/.config/git/worktree-tools}"
else
  worktree_tools="${WORKTREE_TOOLS_DIR:-$HOME/.config/git/worktree-tools}"
fi
worker_cwd=$(cd "$main_checkout" && "$worktree_tools/worktree-create" "$slug" --no-space)

# A new, unique, empty file before the worker starts: a coordinator must never read a stale report.
# BSD mktemp fills only trailing X's, so the .md comes after.
report=$(mktemp "$report_directory/$stage-XXXXXX")
mv "$report" "$report.md"
report="$report.md"

placement=()
position="after the last pane of its row, in the change space"
# A deliver worker opens beside its row; without a row record or change space it starts a row of its own.
if [ "$stage" = "deliver" ] && [ ! -s "$report_directory/stage-panes-$slug" ]; then
  placement=(--new-row)
  position="as the first pane of a new row"
fi
if [ "$stage" = "plan" ]; then
  placement=(--new-row)
  position="as the first pane of the change space"
  # Interactive only: an autonomous plan worker never takes focus from its coordinator.
  [ "$auto" = 1 ] || placement+=(--focus)
fi

intro="You are taking over the $stage stage of docs/changes/$slug, in your own git worktree at \
$worker_cwd, already created. Do not invoke worktree-first, and do not create another worktree."

# The skill's Accept step owns the chain, so the prompt only names the coordinator: the chained
# stage must report to it, not to this pane, which closes itself right after starting that stage.
# implement has no accepted status line to flip, and a deliver worker stops after ship --no-merge,
# so neither chains anywhere.
chain_instruction=""
if [ "$stage" = "plan" ] && [ "$auto" = 0 ]; then
  chain_instruction=" Your coordinator's herdr-app terminal is $coordinator; the skill's Accept step \
starts the next stage with COORDINATOR=$coordinator. If starting the next stage fails, do not retry: \
include one line in your own report file, named next, saying so and why."
fi

# Autonomous delivery: the plan session itself coordinates the stages, so its stage panes report
# to it, and the terminal that started it hears only the final account. The condition comes before the
# report-and-close steps, so the last instruction the worker reads never closes a coordinator.
plan_branch=""
if [ "$stage" = "plan" ] && [ "$auto" = 0 ]; then
  plan_branch=" If plan.md records Delivery: autonomous, follow the plan skill's \
references/autonomous-delivery.md instead of the chain above and the report steps below. You coordinate that \
delivery yourself: pass your own terminal id (\$HC_TERMINAL_ID in your shell) as COORDINATOR to every \
stage, never the coordinator's id above, and keep your pane open after the plan. When the delivery \
ends, write the account file path into $report, send terminal $coordinator the single line Delivery done: \
followed by the account file path with hc send $coordinator, then close your own pane with $pane_cli close. \
Unless plan.md records Delivery: autonomous, do the following."
fi

claude_command=(claude --model "$model")
root_instruction=""
if [ -n "$code_root" ]; then
  settings_file="${HERDR_APP_CAMPAIGN_SETTINGS:-}"
  if [ -z "$settings_file" ] || [ ! -f "$settings_file" ]; then
    echo "HERDR_APP_CODE_ROOT needs HERDR_APP_CAMPAIGN_SETTINGS: the campaign's settings.json." >&2
    exit 1
  fi
  claude_command=(env "HERDR_APP_CODE_ROOT=$code_root" claude --setting-sources "project,local" --settings "$settings_file" --model "$model")
  root_instruction=" Use the code root $code_root: read skills from $code_root/agents/.agents/skills/<name>/SKILL.md \
and run scripts from $code_root/agents/.agents/skills/<name>/scripts and $code_root/agents/.agents/bin, never the \
stowed copies under your home folder. Nested stages inherit HERDR_APP_CODE_ROOT."
fi

prompt="$intro $role_instruction$brainstorm_instruction$root_instruction Read the applicable agents.md and \
CLAUDE.md first. $acceptance_instruction$chain_instruction$auto_instruction$campaign_instruction$plan_branch $report_instruction $report. Then \
report back to the agent that handed this over, in herdr-app terminal $coordinator: run hc send $coordinator with \
the single line $ready_word followed by that file path, as one quoted argument. Quote the path yourself. \
That call can fail while the coordinator is busy, so if it fails, wait a few seconds and send it \
again, at most twelve times. Whether that report line gets through or not, then run \
$pane_cli close (it closes the pane of your own terminal, \$HC_TERMINAL_ID, not the coordinator's) to \
close your own pane; the report is on disk regardless, so nothing is lost."

# herdr-app-pane places the pane, lists it in the row record (deliver closes the row's idle stage panes
# once the PR exists), and waits until hc shows claude; a claude that never starts closes its pane again.
terminal=$("$pane_cli" open "$worker_cwd" --row "$slug" ${placement[@]+"${placement[@]}"} -- "${claude_command[@]}" $permission_args "$prompt")

echo "Handed the $stage stage of docs/changes/$slug to terminal $terminal $position. Its \
report will land in $report."
