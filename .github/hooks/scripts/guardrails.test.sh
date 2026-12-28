#!/usr/bin/env bash
# Tests guardrails.sh: what it must stop, what it must ask about, and what it
# must leave alone.
#
# Usage: bash .github/hooks/scripts/guardrails.test.sh

# The $ names in single quotes are text to match, not variables.
# shellcheck disable=SC2016,SC2088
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
# Anything that asks on Windows must be refused in the cloud, which ignores "ask".
check() {
  check_mode "$1" "$2" "$3" --can-ask
  [[ "$1" != ask ]] || check_mode deny "$2 (cloud)" "$3"
}

check_mode() {
  local expected="$1" label="$2" payload="$3" output actual status
  shift 3
  output="$(printf '%s' "$payload" | bash "$GUARDRAIL" "$@" 2>&1)"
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
bash_is deny "git config core.hooksPath ''"
ps_is   deny 'git config core.hooksPath ""'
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
bash_is ask 'az bicep publish --file main.bicep --target br:x.azurecr.io/a:v1 --force'
bash_is ask 'az webapp deployment list-publishing-profiles -g rg -n app'
bash_is ask 'az webapp config appsettings list -g rg -n app'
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
ps_is   deny 'cmd /c rd /s /q src'
ps_is   deny 'cmd.exe /d /c rd /s /q src'
ps_is   deny 'wsl rm -rf src'
bash_is deny "bash -c 'cd /tmp && pwd'; rm -rf src"
bash_is deny '(cd /tmp && pwd); rm -rf src'
bash_is deny 'x="$(cd /tmp && pwd)"; rm -rf src'
bash_is pass '(cd /tmp/work && rm -rf *)'
bash_is pass 'rm -rf src/Biotrackr.UI/bin src/Biotrackr.UI/obj'
bash_is pass 'rm -rf /tmp/work'
bash_is pass 'cd /tmp/work && rm -rf *'
bash_is pass 'rm -f src/a.txt'
bash_is pass 'rm -rf "$work"'
ps_is   pass 'Remove-Item "$env:TEMP\work" -Recurse -Force'
ps_is   pass 'Remove-Item .git\index.lock -Force'

# --- Changing guarded files from a shell ---
bash_is ask  "printf '{}' > .github/hooks/guardrails.json"
bash_is ask  'echo x >> infra/core/main.bicep 2>&1'
bash_is ask  $'cat > infra/core/main.bicep <<EOF\nparam x string\nEOF'
bash_is ask  'cd infra/core && echo x > main.bicep'
bash_is ask  'rm -f .github/hooks/guardrails.json'
bash_is ask  'rm -rf infra/core'
bash_is ask  'git rm .github/workflows/deploy-ui.yml'
bash_is ask  "sed -i 's/a/b/' infra/core/main.bicep"
bash_is ask  'echo x | tee -a infra/core/main.bicep'
bash_is ask  'cp /tmp/a.bicep infra/core/main.bicep 2>/dev/null'
bash_is ask  'mv infra/core/main.bicep /tmp/'
ps_is   ask  "Set-Content .github/hooks/guardrails.json '{}'"
ps_is   ask  'Set-Content -Path .github\workflows\deploy-ui.yml -Value x'
ps_is   ask  'Copy-Item a.bicep -Destination infra\core\main.bicep'
ps_is   ask  '"x" | Out-File infra/core/main.bicep'
bash_is pass 'cat infra/core/main.bicep'
bash_is pass 'cat infra/core/main.bicep > /tmp/copy.bicep'
bash_is pass 'cp infra/core/main.bicep /tmp/copy.bicep'
bash_is pass "sed -n '1,5p' infra/core/main.bicep"
bash_is pass "sed -i 's#infra/core/x#y#' README.md"
bash_is pass 'grep -rn x infra/core/ 2>/dev/null'
bash_is pass 'git add infra/core/main.bicep'
ps_is   pass 'Set-Content notes.md -Value "see infra/core/main.bicep"'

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

# --- An agent that may only write security notes ---
notes_is() {
  json_escape "$REPO"; local cwd="$REPLY"
  json_escape "$3"
  check_mode "$1" "security notes: $2 $3" "{\"cwd\":\"$cwd\",\"toolName\":\"$2\",\"toolArgs\":{\"$4\":\"$REPLY\"}}" --only-security-notes
}
notes_is pass create "$REPO/docs/scratch/threat-models/chat.json" path
notes_is pass edit   "$REPO/docs/scratch/security-plans/chat.md" path
notes_is pass edit   "docs/scratch/threat-models/chat.json" path
notes_is pass view   "$REPO/README.md" path
notes_is deny edit   "$REPO/README.md" path
notes_is deny create "$REPO/docs/scratch/notes.md" path
notes_is deny create "$REPO/docs/scratch/threat-models-public.json" path
notes_is deny edit   "$REPO/docs/scratch/threat-models/../../security.md" path
notes_is deny create "/tmp/docs/scratch/threat-models/chat.json" path
notes_is deny create "$REPO/DOCS/scratch/threat-models/chat.json" path
notes_is deny create "docs/scratch/Threat-Models/chat.json" path
notes_is deny create "$REPO/DOCS/scratch/threat-models/docs/scratch/threat-models/chat.json" path
json_escape "$REPO/DOCS/scratch/threat-models"
check_mode deny "security notes: a relative path in a folder with other capitals" \
  "{\"cwd\":\"$REPLY\",\"toolName\":\"create\",\"toolArgs\":{\"path\":\"chat.json\"}}" --only-security-notes
json_escape "$REPO/docs/scratch/threat-models"
check_mode pass "security notes: a relative path in the right folder" \
  "{\"cwd\":\"$REPLY\",\"toolName\":\"create\",\"toolArgs\":{\"path\":\"chat.json\"}}" --only-security-notes
notes_is deny bash   "ls" command
notes_is deny task   "security-review" agent_type
notes_is deny task   "general-purpose" agent_type
notes_is deny task   "hve-core:code-review-security" agent_type
notes_is pass task   "backend-engineer" agent_type
decide   pass task   agent_type "security-review"
notes_is deny apply_patch $'*** Begin Patch\n*** Add File: docs/scratch/threat-models/a.json\n+{}\n*** Update File: README.md\n@@\n-a\n+b\n*** End Patch' input
check_mode deny "security notes: a call it cannot read" 'not json' --only-security-notes
if grep -q -- --only-security-notes .github/agents/security-engineer.agent.md; then
  PASSED=$(( PASSED + 1 ))
else
  FAILED=$(( FAILED + 1 ))
  echo "FAILED: security-engineer.agent.md no longer passes --only-security-notes, so that agent could edit any file. Put the hook back." >&2
fi

# --- The check that runs after that agent saves a threat model ---
# model_is <text the result must have, or "nothing"> <label> <payload>
model_is() {
  local output
  output="$(printf '%s' "$3" | pwsh -NoProfile -File .github/hooks/scripts/check-threat-model.ps1 2>&1)"
  if [[ "$1" == nothing && -z "$output" ]] || [[ "$1" != nothing && "$output" == '{"additionalContext":"'*"$1"* ]]; then
    PASSED=$(( PASSED + 1 ))
  else
    FAILED=$(( FAILED + 1 ))
    printf 'FAILED: model check: %s\n  expected: %s\n  got:      %s\n' "$2" "$1" "$output" >&2
  fi
}
if command -v pwsh >/dev/null; then
  MODELS="docs/scratch/threat-models"
  MODEL="guardrail-test-$$.json"
  mkdir -p "$MODELS"
  trap 'rm -f "$MODELS/$MODEL"' EXIT
  json_escape "$REPO/$MODELS/$MODEL"; SAVED="{\"toolName\":\"edit\",\"toolArgs\":{\"path\":\"$REPLY\"}}"
  json_escape $'*** Begin Patch\n*** Update File: '"$MODELS/$MODEL"$'\n@@\n-a\n+b\n*** End Patch'; PATCHED="{\"toolName\":\"apply_patch\",\"toolArgs\":\"$REPLY\"}"

  cp .github/skills/threat-model/assets/example.json "$MODELS/$MODEL"
  model_is "model check: OK" "a sound model" "$SAVED"
  model_is "model check: OK" "a sound model, saved as a patch" "$PATCHED"
  sed -i 's/"Information disclosure"/"Leak"/' "$MODELS/$MODEL"
  model_is "NOT finished" "a threat type that does not exist" "$SAVED"
  printf '{"version": "2.6.2", "detail": ]}' > "$MODELS/$MODEL"
  model_is "not valid JSON" "a file that is not JSON" "$PATCHED"
  model_is nothing "a file outside the folder" "{\"toolName\":\"edit\",\"toolArgs\":{\"path\":\"README.md\"}}"
  model_is nothing "a path that climbs out of the folder" "{\"toolName\":\"edit\",\"toolArgs\":{\"path\":\"$MODELS/../../../package.json\"}}"
  model_is nothing "a model that was deleted" "{\"toolName\":\"edit\",\"toolArgs\":{\"path\":\"$MODELS/not-there.json\"}}"
else
  echo "Not checked: check-threat-model.ps1, because pwsh is not installed." >&2
fi
if grep -q check-threat-model.ps1 .github/agents/security-engineer.agent.md; then
  PASSED=$(( PASSED + 1 ))
else
  FAILED=$(( FAILED + 1 ))
  echo "FAILED: security-engineer.agent.md no longer runs check-threat-model.ps1, so a broken threat model would go unnoticed. Put the hook back." >&2
fi

# The cloud runs the "bash" entry, so that one must never be able to ask.
if grep -E '"(bash|command)":' .github/hooks/guardrails.json | grep -q -- --can-ask; then
  FAILED=$(( FAILED + 1 ))
  echo "FAILED: the bash entry in guardrails.json passes --can-ask, so the cloud agent would ignore the guardrail. Remove it." >&2
else
  PASSED=$(( PASSED + 1 ))
fi

echo "guardrails: $PASSED passed, $FAILED failed"
(( FAILED == 0 ))
