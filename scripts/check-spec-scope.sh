#!/usr/bin/env bash
# Checks that a piece of work only changed the files its approved plan allows.
#
# Every task in specs/<NNNN-slug>/plan.md has a "Files:" list. The approved plan is the
# one on the base branch, because merging it is the owner's approval. A copy that was
# edited on this branch is ignored, so nobody can widen their own list.
#
# Usage:
#   bash scripts/check-spec-scope.sh 0001              # compare the changes with the plan
#   bash scripts/check-spec-scope.sh 0001 --plan       # check a draft plan's Files lists
#   bash scripts/check-spec-scope.sh 0001 --base main  # compare with another branch
#
# A Files entry is one path in backticks: a file, or a folder ending in "/".
#
# Exit codes:
#   0  everything is inside the plan
#   1  could not run: the setup is wrong, not the change
#   2  something is outside the plan, or there is no approved plan

set -uo pipefail

ID=""
BASE="origin/main"
DRAFT=0

cannot_run() {
  echo "SCOPE CHECK CANNOT RUN: $1" >&2
  exit 1
}

while [ $# -gt 0 ]; do
  case "$1" in
    --plan) DRAFT=1 ;;
    --base)
      BASE="${2:-}"
      [ -n "$BASE" ] || cannot_run "--base needs a branch, such as --base origin/main"
      shift
      ;;
    -h|--help) sed -n '2,19p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
    [0-9][0-9][0-9][0-9]) ID="$1" ;;
    *) cannot_run "'$1' is not a four-digit spec number. Example: bash scripts/check-spec-scope.sh 0001" ;;
  esac
  shift
done
[ -n "$ID" ] || cannot_run "give the four-digit spec number. Example: bash scripts/check-spec-scope.sh 0001"

ROOT="$(git rev-parse --show-toplevel 2>/dev/null)" || cannot_run "this is not a Git repository"
cd "$ROOT" || exit 1

# --- Read the plan ------------------------------------------------------------

if [ "$DRAFT" = 1 ]; then
  FOLDERS="$(find specs -mindepth 1 -maxdepth 1 -type d -name "$ID-*" 2>/dev/null | sort)"
else
  git rev-parse --verify --quiet "$BASE^{commit}" >/dev/null || cannot_run "there is no branch '$BASE'. Run: git fetch origin"
  FOLDERS="$(git ls-tree -d --name-only "$BASE" specs/ | grep -E "^specs/$ID-" || true)"
fi

if [ "$(grep -c . <<< "$FOLDERS")" -gt 1 ]; then
  cannot_run "more than one folder starts with $ID: $(tr '\n' ' ' <<< "$FOLDERS"). Renumber one of them."
fi

PLAN="$FOLDERS/plan.md"
if [ "$DRAFT" = 1 ]; then
  [ -n "$FOLDERS" ] && [ -f "$PLAN" ] || cannot_run "there is no specs/$ID-*/plan.md to check"
  PLAN_TEXT="$(cat "$PLAN")"
elif [ -z "$FOLDERS" ] || ! PLAN_TEXT="$(git show "$BASE:$PLAN" 2>/dev/null)"; then
  {
    echo "NOT APPROVED: there is no specs/$ID-*/plan.md on $BASE."
    echo "  why:  merging the plan is the owner's approval, and nothing is built before that"
    echo "  next: stop, and ask the owner to merge the plan. If they already have, run: git fetch origin"
  } >&2
  exit 2
fi

# Prints "task <name>" for each task heading, and "path <entry>" for each entry in a
# Files list. The list can be on one line or in indented bullets below it.
parse_plan() {
  tr -d '\r' <<< "$PLAN_TEXT" | awk '
    function entries(text) {
      while (match(text, /`[^`]+`/)) {
        print "path " substr(text, RSTART + 1, RLENGTH - 2)
        text = substr(text, RSTART + RLENGTH)
      }
    }
    /^[ \t]*```/ { fenced = !fenced; next }
    fenced { next }
    /^#+ +(\[[ x]\] +)?T[0-9]+/ { sub(/^#+ +(\[[ x]\] +)?/, ""); print "task " $0; listing = 0; next }
    /^#/ { listing = 0; next }
    /^[*-] +(\*\*)?Files:/ { listing = 1; entries($0); next }
    listing && /^[ \t]+[*-] / { entries($0); next }
    /^[^ \t]/ { listing = 0 }
  '
}

ALLOWED=()
PROBLEMS=()
TASK=""
TASKS=0
ENTRIES=0

finish_task() {
  if [ -n "$TASK" ] && [ "$ENTRIES" -eq 0 ]; then
    PROBLEMS+=("$TASK: has no Files list. Add a line such as: * Files: \`src/Biotrackr.Sleep.Api/\`")
  fi
}

while IFS= read -r line; do
  case "$line" in
    "task "*) finish_task; TASK="${line#task }"; TASKS=$(( TASKS + 1 )); ENTRIES=0 ;;
    "path "*)
      raw="${line#path }"; entry="${raw#./}"
      ENTRIES=$(( ENTRIES + 1 ))
      case "$entry" in
        /*|*..*|*'*'*|*'?'*|*\\*)
          PROBLEMS+=("$TASK: '$entry' is not a plain path from the repository root. Use a file, or a folder ending in /, with no wildcards.") ;;
        */*/*|*/*[!/]) ALLOWED+=("$entry") ;;
        */) PROBLEMS+=("$TASK: '$entry' is a whole top-level folder, which allows almost anything. Name the folder or files inside it.") ;;
        *)
          # A file in the root may be deleted by this work, or not exist yet. A single word
          # is more likely to be code, unless it is written as ./Name.
          if [ -f "$entry" ] || git cat-file -e "$BASE:$entry" 2>/dev/null || [[ "$entry" == *.* || "$raw" == ./* ]]; then
            ALLOWED+=("$entry")
          else
            PROBLEMS+=("$TASK: '$entry' is not a path. Put only paths in backticks in a Files list. For a new file in the root, write ./$entry")
          fi ;;
      esac
      ;;
  esac
done < <(parse_plan)
finish_task
[ "$TASKS" -gt 0 ] || PROBLEMS+=("the plan has no tasks. Each one needs a heading such as: ### T1: Add the field")

if [ "$DRAFT" = 1 ]; then
  for entry in ${ALLOWED[@]+"${ALLOWED[@]}"}; do
    # A new file is fine, but a missing parent folder is usually a typing mistake.
    parent="$(dirname "$entry")"
    if [ "$parent" = . ] && [ ! -e "$entry" ]; then
      echo "note: there is no '$entry' in the root yet. Remove it if it is code and not a new file."
    elif [ ! -e "$entry" ] && [ ! -d "$parent" ]; then
      echo "note: '$entry' and its parent folder do not exist yet. Check the spelling."
    fi
  done
fi

if [ ${#PROBLEMS[@]} -gt 0 ]; then
  {
    echo "PLAN NEEDS FIXING: $PLAN"
    printf '  - %s\n' "${PROBLEMS[@]}"
    if [ "$DRAFT" = 1 ]; then echo "  next: fix the lists above, then run this again"
    else echo "  next: stop. The approved plan cannot be checked, so the owner has to merge a fixed one"; fi
  } >&2
  exit 2
fi

if [ "$DRAFT" = 1 ]; then
  echo "scope: the Files lists in $PLAN can be checked ($TASKS tasks)."
  exit 0
fi

# --- Compare the changes ------------------------------------------------------

MERGE_BASE="$(git merge-base "$BASE" HEAD 2>/dev/null)" || cannot_run "this branch and $BASE have no history in common"

# Commits, uncommitted edits, deletions and both sides of a move, then new files.
CHANGED="$({
  git -c core.quotePath=false diff --name-only --no-renames "$MERGE_BASE"
  git -c core.quotePath=false ls-files --others --exclude-standard
} | sort -u)"

if [ -z "$CHANGED" ]; then
  echo "scope: nothing has changed since $BASE, so there was nothing to compare."
  exit 0
fi

OUTSIDE=()
APPROVED_DOCS=()
COUNT=0
while IFS= read -r file; do
  COUNT=$(( COUNT + 1 ))
  case "$file" in
    "$FOLDERS/changes.md"|"$FOLDERS/review.md"|specs/FRICTION.md) continue ;;
    "$FOLDERS/research.md"|"$FOLDERS/spec.md"|"$FOLDERS/plan.md") APPROVED_DOCS+=("$file"); continue ;;
  esac
  inside=0
  for entry in ${ALLOWED[@]+"${ALLOWED[@]}"}; do
    case "$entry" in
      */) [[ "$file" != "$entry"* ]] || inside=1 ;;
      *)  [ "$file" != "$entry" ] || inside=1 ;;
    esac
  done
  [ "$inside" = 1 ] || OUTSIDE+=("$file")
done <<< "$CHANGED"

if [ ${#OUTSIDE[@]} -gt 0 ] || [ ${#APPROVED_DOCS[@]} -gt 0 ]; then
  {
    if [ ${#OUTSIDE[@]} -gt 0 ]; then
      echo "OUTSIDE THE PLAN: these files changed, but no task in $PLAN on $BASE lists them:"
      printf '  - %s\n' "${OUTSIDE[@]}"
    fi
    if [ ${#APPROVED_DOCS[@]} -gt 0 ]; then
      echo "APPROVED FILES CHANGED: the owner has not approved these versions yet:"
      printf '  - %s\n' "${APPROVED_DOCS[@]}"
    fi
    echo "  next: undo a change you did not need. If the work does need it, stop and ask the"
    echo "        owner to merge an updated plan. Do not edit the plan to make this pass."
  } >&2
  exit 2
fi

echo "scope: OK. All $COUNT changed files are inside $PLAN on $BASE."
exit 0
