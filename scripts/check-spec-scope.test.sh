#!/usr/bin/env bash
# Tests check-spec-scope.sh: what it must report, and what it must leave alone.
#
# Usage: bash scripts/check-spec-scope.test.sh

# The backticks in single quotes are Markdown, not commands.
# shellcheck disable=SC2016
set -uo pipefail

SCRIPT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/check-spec-scope.sh"
readonly SCRIPT
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

PASSED=0
FAILED=0

plan() {
  printf '%s\n' '# Plan' '' '### T1: Change the API' '' '* Files: `src/Api/Handler.cs`, `src/Api.Tests/`' '* Check: x' \
    '' '### T2: Change the docs' '' '* **Files:**' '  * `docs/guide.md`' '  * `README.md`' '* Check: x'
}

# A repository with an approved plan on origin/main, on a new branch.
new_repo() {
  REPO="$WORK/repo-$RANDOM$RANDOM"
  mkdir -p "$REPO/src/Api" "$REPO/src/Api.Tests" "$REPO/src/Other" "$REPO/docs" "$REPO/specs/0001-thing"
  cd "$REPO" || exit 1
  git init --quiet --initial-branch=main
  git config user.name t; git config user.email t@example.invalid; git config core.autocrlf false
  echo a > src/Api/Handler.cs; echo a > src/Api.Tests/HandlerShould.cs; echo a > src/Other/Other.cs
  echo a > docs/guide.md; echo a > README.md; echo a > specs/FRICTION.md; echo a > specs/0001-thing/spec.md
  "${1:-plan}" > specs/0001-thing/plan.md
  git add -A; git commit --quiet -m base
  git update-ref refs/remotes/origin/main HEAD
  git checkout --quiet -b work
}

# expect <exit code> <text in the output> <label> [arguments]
expect() {
  local code="$1" text="$2" label="$3" output status
  shift 3
  output="$(bash "$SCRIPT" "${@:-0001}" 2>&1)"; status=$?
  if [ "$status" -eq "$code" ] && [[ "$output" == *"$text"* ]]; then
    PASSED=$(( PASSED + 1 ))
  else
    FAILED=$(( FAILED + 1 ))
    printf 'FAILED: %s\n  expected: exit %s with "%s"\n  got:      exit %s with "%s"\n' "$label" "$code" "$text" "$status" "$output" >&2
  fi
}

# Without this, a case whose setup changed nothing would pass and prove nothing.
changed() {
  if [ -z "$(git status --porcelain)" ] && [ "$(git rev-parse HEAD)" = "$(git rev-parse origin/main)" ]; then
    FAILED=$(( FAILED + 1 )); echo "FAILED: the setup for '$1' changed nothing" >&2
  fi
}

# --- Must pass ---

new_repo; echo b > src/Api/Handler.cs; changed "listed file"
expect 0 "scope: OK. All 1" "a listed file"

new_repo; echo b > src/Api.Tests/New.cs; changed "new file"
expect 0 "scope: OK" "a new file in a listed folder"

new_repo; echo b > docs/guide.md; echo b > README.md; changed "bullets"
expect 0 "scope: OK. All 2" "files listed as bullets"

new_repo; echo b > specs/0001-thing/changes.md; echo b > specs/0001-thing/review.md; echo b >> specs/FRICTION.md; changed "records"
expect 0 "scope: OK. All 3" "the work's own records"

# The blank line matters: with a stray \r it looks like the end of the list.
crlf_plan() { printf '%s\r\n' '### T1: One' '* Files:' '' '  * `src/Api/Handler.cs`'; }
new_repo crlf_plan; echo b > src/Api/Handler.cs; changed "CRLF"
expect 0 "scope: OK" "a plan with Windows line endings"

new_repo; expect 0 "nothing to compare" "no changes says so"

# Main moving on is not this branch's change.
new_repo; echo b > src/Api/Handler.cs; git commit --quiet -am work
git checkout --quiet main; echo b > src/Other/Other.cs; git commit --quiet -am other; git update-ref refs/remotes/origin/main HEAD; git checkout --quiet work
expect 0 "scope: OK. All 1" "changes that others merged to main"

new_repo; rm README.md; changed "root delete"
expect 0 "scope: OK. All 1" "deleting a listed file in the root"

new_root() { printf '%s\n' '### T1: One' '* Files: `NEW.md`, `./Makefile`'; }
new_repo new_root; echo b > NEW.md; echo b > Makefile; changed "root files"
expect 0 "scope: OK. All 2" "new files in the root"

# --- Must fail ---

new_repo; echo b > src/Other/Other.cs; changed "edit"
expect 2 "src/Other/Other.cs" "an edit outside the plan"

new_repo; echo b > src/Other/Other.cs; git commit --quiet -am work; changed "commit"
expect 2 "src/Other/Other.cs" "a commit outside the plan"

new_repo; rm src/Other/Other.cs; changed "delete"
expect 2 "src/Other/Other.cs" "a deletion outside the plan"

new_repo; git mv src/Other/Other.cs src/Api.Tests/Other.cs; changed "move"
expect 2 "src/Other/Other.cs" "a move from outside into a listed folder"

new_repo; echo b > src/Other/New.cs; changed "untracked"
expect 2 "src/Other/New.cs" "a new file outside the plan"

new_repo; mkdir src/Api.TestsExtra; echo b > src/Api.TestsExtra/x.cs; changed "prefix"
expect 2 "src/Api.TestsExtra/x.cs" "a folder whose name starts like a listed one"

new_repo; sed -i 's#`src/Api/Handler.cs`#`src/Other/`#' specs/0001-thing/plan.md; echo b > src/Other/Other.cs; changed "widened"
expect 2 "src/Other/Other.cs" "a plan widened on the branch does not count"
expect 2 "APPROVED FILES CHANGED" "a plan changed on the branch is reported"

new_repo; expect 2 "NOT APPROVED" "a spec that is not on main" 0002

new_repo; mkdir specs/0002-new; plan > specs/0002-new/plan.md; git add -A; git commit --quiet -m draft; changed "draft"
expect 2 "NOT APPROVED" "a plan that is only on the branch" 0002

# --- Draft plans ---

new_repo; expect 0 "can be checked (2 tasks)" "a good draft" 0001 --plan

draft() { new_repo; "$1" > specs/0001-thing/plan.md; }
no_files() { printf '%s\n' '### T1: One' '* Files: `src/Api/Handler.cs`' '### T2: Two' '* Check: x'; }
draft no_files; expect 2 "T2: Two: has no Files list" "a task with no Files list" 0001 --plan
too_broad() { printf '%s\n' '### T1: One' '* Files: `src/`'; }
draft too_broad; expect 2 "whole top-level folder" "a whole top-level folder" 0001 --plan
wildcard() { printf '%s\n' '### T1: One' '* Files: `src/**/*.cs`'; }
draft wildcard; expect 2 "no wildcards" "a wildcard" 0001 --plan
not_a_path() { printf '%s\n' '### T1: One' '* Files: `src/Api/Handler.cs` (rename `Thing`)'; }
draft not_a_path; expect 2 "'Thing' is not a path" "code in a Files list" 0001 --plan
draft new_root; expect 0 "there is no 'NEW.md' in the root yet" "new root files in a draft, with a note" 0001 --plan
no_tasks() { printf '%s\n' '# Plan' 'Some words.'; }
draft no_tasks; expect 2 "the plan has no tasks" "no tasks" 0001 --plan
example() { printf '%s\n' '```markdown' '### T9: Example' '```' '### T1: One' '* Files: `src/Api/Handler.cs`'; }
draft example; expect 0 "(1 tasks)" "an example in a code block is ignored" 0001 --plan

# --- Cannot run ---

new_repo; expect 1 "four-digit" "a bad spec number" 1
new_repo; expect 1 "git fetch origin" "a missing base branch" 0001 --base origin/nope

echo "check-spec-scope: $PASSED passed, $FAILED failed"
[ "$FAILED" -eq 0 ]
