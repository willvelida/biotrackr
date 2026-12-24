#!/usr/bin/env bash
# Tests guardrails.sh: what it must stop, what it must ask about, and what it
# must leave alone.
#
# Usage: bash .github/hooks/scripts/guardrails.test.sh

set -uo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/../../.." || exit 1
readonly GUARDRAIL=".github/hooks/scripts/guardrails.sh"
REPO="$(pwd -W 2>/dev/null || pwd)"
readonly REPO

PASSED=0
FAILED=0

json_escape() {
  local text="$1"
  text="${text//\\/\\\\}"; text="${text//\"/\\\"}"
  text="${text//$'\n'/\\n}"; text="${text//$'\t'/\\t}"
  REPLY="$text"
}

# check <expected> <label> <payload>
check() {
  local expected="$1" label="$2" payload="$3" output actual status
  output="$(printf '%s' "$payload" | bash "$GUARDRAIL" 2>&1)"
  status=$?

  case "$output" in
    '') actual=pass ;;
    '{"permissionDecision":"deny","permissionDecisionReason":"'?*'"}') actual=deny ;;
    '{"permissionDecision":"ask","permissionDecisionReason":"'?*'"}') actual=ask ;;
    *) actual="unreadable output: $output" ;;
  esac
  (( status == 0 )) || actual="exit $status: $output"

  if [[ "$actual" == "$expected" ]]; then
    PASSED=$(( PASSED + 1 ))
  else
    FAILED=$(( FAILED + 1 ))
    printf 'FAILED: %s\n  expected: %s\n  got:      %s\n' "$label" "$expected" "$actual" >&2
  fi
}

# decide <expected> <tool> <argument name> <value> [string|object]
# Copilot can send the arguments as an object, or as a string holding JSON.
decide() {
  local expected="$1" tool="$2" field="$3" value="$4" form="${5:-object}" args cwd
  json_escape "$REPO"; cwd="$REPLY"
  json_escape "$value"; args="{\"$field\":\"$REPLY\",\"description\":\"x\"}"
  if [[ "$form" == string ]]; then json_escape "$args"; args="\"$REPLY\""; fi
  check "$expected" "$tool ($form): $value" \
    "{\"sessionId\":\"s\",\"timestamp\":1,\"cwd\":\"$cwd\",\"toolName\":\"$tool\",\"toolArgs\":$args}"
}

bash_is() { decide "$1" bash command "$2"; }
ps_is()   { decide "$1" powershell command "$2"; }
edit_is() { decide "$1" edit path "$2"; }

# --- Skipping the git hooks ---
bash_is deny 'git commit --no-verify -m "x"'
decide  deny bash command 'git commit --no-verify -m "x"' string
bash_is deny 'git add -A && git commit -s -m "fix: x" --no-verify'
bash_is deny 'git commit -nm "x"'
bash_is deny 'git -C src commit -an -m x'
bash_is deny 'git push --no-verify'
bash_is deny 'BIOTRACKR_SKIP_HOOKS=1 git commit -m x'
bash_is deny 'export BIOTRACKR_SKIP_HOOKS=1'
bash_is deny 'git config core.hooksPath /dev/null'
bash_is deny 'git config --unset core.hooksPath'
bash_is deny 'git -c core.hooksPath=/dev/null commit -m x'
bash_is deny 'bash -c "git commit --no-verify -m x"'
bash_is deny 'timeout 60 git commit --no-verify -m x'
bash_is deny 'out="$(git commit --no-verify -m x)"'
bash_is deny $'git commit \\\n  --no-verify -m x'
bash_is deny $'cat > a.md <<EOF\nhello\nEOF\ngit commit --no-verify -m x'
ps_is   deny '$env:BIOTRACKR_SKIP_HOOKS = "1"; git commit -m x'
ps_is   deny "\$env:BIOTRACKR_SKIP_HOOKS='1'"
ps_is   deny '& "C:\Program Files\Git\cmd\git.exe" commit --no-verify -m x'

bash_is pass 'git status'
bash_is pass 'git commit -s -m "docs: explain why --no-verify is blocked"'
bash_is pass 'git commit -s -m "-n is not a flag here"'
bash_is pass 'git config core.hooksPath .githooks'
bash_is pass 'git config --get core.hooksPath'
bash_is pass 'git config core.hooksPath'
bash_is pass 'grep -rn "BIOTRACKR_SKIP_HOOKS\|--no-verify" .githooks'
bash_is pass 'git cherry-pick -n abc123'
bash_is pass $'# don\'t use --no-verify\ngit log -n 5'
bash_is pass $'cat > notes.md <<\'EOF\'\ngit commit --no-verify\nit\'s blocked\nEOF\ngit status'
bash_is pass $'git commit -m "$(cat <<\'EOF\'\nfix: stop\n\ngit push --force is blocked\nEOF\n)"'
ps_is   pass $'$t = @\'\ngit commit --no-verify\nit\'s blocked\n\'@\ngit status'

# --- Force pushing ---
bash_is deny 'git push --force origin main'
bash_is deny 'git push -f'
bash_is deny 'git push --force-with-lease'
bash_is deny 'git push origin +main'
bash_is deny 'git push -uf origin feat/x'
bash_is pass 'git push -u origin feat/x'
bash_is pass 'git push -u origin fix/force-flag'
bash_is pass 'git fetch --force'

# --- Loading secrets ---
bash_is deny 'source scripts/pull-dev-secrets.sh'
bash_is deny './scripts/pull-dev-secrets.sh'
ps_is   deny 'bash scripts\pull-dev-secrets.sh'
bash_is pass 'cat scripts/pull-dev-secrets.sh'
bash_is pass 'git diff scripts/pull-dev-secrets.sh'

# --- Azure ---
bash_is ask 'az login'
bash_is ask 'az deployment group create -g rg -f main.bicep'
bash_is ask 'az containerapp update -n x -g y --image show'
bash_is ask 'az keyvault secret show --vault-name v -n s'
bash_is ask 'az cosmosdb keys list -n x -g y'
bash_is ask 'az account get-access-token'
bash_is ask 'az rest --method delete --url https://management.azure.com/x'
bash_is ask 'cd infra && azd up'
bash_is pass 'az bicep build --file infra/core/main.bicep'
bash_is pass 'az containerapp show -n x -g y'
bash_is pass 'az containerapp logs show -n x -g y'
bash_is pass 'az deployment group what-if -g rg -f main.bicep'
bash_is pass 'az rest --url https://management.azure.com/x'
bash_is pass 'echo "run az login first"'
bash_is deny 'az login && git push --force'

# --- Deleting folders ---
bash_is deny 'rm -rf .'
bash_is deny 'rm -rf *'
bash_is deny 'rm -rf .git'
bash_is deny 'rm -fr ./src/'
bash_is deny 'rm -r -f src/*'
bash_is deny 'rm -rf ..'
bash_is deny 'rm -rf /'
bash_is deny 'rm -rf ~'
bash_is deny 'rm -rf "$HOME/"'
bash_is deny 'rm -rf bin src'
bash_is deny "rm -rf '$REPO'"
bash_is deny 'cd src && rm -rf .'
ps_is   deny 'Remove-Item -Recurse -Force src'
ps_is   deny 'Remove-Item C:\ -Recurse'
ps_is   deny 'Remove-Item $env:USERPROFILE -Recurse -Force'
ps_is   deny 'Remove-Item bin,.git -Recurse'
ps_is   deny 'cmd /c "rd /s /q src"'
bash_is pass 'rm -rf src/Biotrackr.UI/bin src/Biotrackr.UI/obj'
bash_is pass 'rm -rf /tmp/work'
bash_is pass 'cd /tmp/work && rm -rf *'
bash_is pass 'rm -f src/a.txt'
bash_is pass 'rm -rf "$work"'
ps_is   pass 'Remove-Item "$env:TEMP\work" -Recurse -Force'
ps_is   pass 'Remove-Item .git\index.lock -Force'

# --- Editing guarded files ---
edit_is ask  "$REPO/infra/core/main.bicep"
edit_is ask  "$REPO/infra/apps/../core/main.bicep"
edit_is ask  'C:\repo\biotrackr\infra\core\main.bicep'
edit_is ask  "$REPO/.github/workflows/deploy-ui.yml"
edit_is ask  "$REPO/.github/hooks/scripts/guardrails.sh"
decide  ask  create path "$REPO/.github/hooks/other.json"
decide  ask  str_replace_editor path "$REPO/infra/core/main.bicep" string
decide  ask  apply_patch input $'*** Begin Patch\n*** Update File: README.md\n@@\n-a\n+b\n*** Update File: infra/core/main.bicep\n@@\n-a\n+b\n*** End Patch'
edit_is pass "$REPO/infra/apps/ui/main.bicep"
edit_is pass "$REPO/.github/workflows/pr-tests.yml"
edit_is pass "$REPO/docs/infrastructure.md"
decide  pass view path "$REPO/infra/core/main.bicep"
decide  pass apply_patch input $'*** Begin Patch\n*** Update File: README.md\n@@\n-a\n+see infra/core/ and git push --force\n*** End Patch'

json_escape "$REPO/README.md"
check pass "an edit is judged by its path, not by the text being written" \
  "{\"cwd\":\"/x\",\"toolName\":\"edit\",\"toolArgs\":{\"path\":\"$REPLY\",\"new_str\":\"infra/core/ rm -rf / --no-verify\"}}"

json_escape $'*** Begin Patch\n*** Delete File: infra/core/main.bicep\n*** End Patch'
check ask "a patch sent as plain text instead of JSON" \
  "{\"cwd\":\"/x\",\"toolName\":\"apply_patch\",\"toolArgs\":\"$REPLY\"}"

check ask "a call it cannot read is not waved through" 'not json'
check ask "a shell call with no command is not waved through" \
  '{"cwd":"/x","toolName":"bash","toolArgs":{}}'

echo "guardrails: $PASSED passed, $FAILED failed"
(( FAILED == 0 ))
