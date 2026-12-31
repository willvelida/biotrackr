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

# --- Merging, workflow runs and settings on GitHub ---
# all_are <expected> <shell> <text in front> <command>...
all_are() {
  local expected="$1" shell="$2" before="$3" command
  shift 3
  for command in "$@"; do decide "$expected" "$shell" command "$before$command"; done
}

all_are deny bash 'gh ' 'pr merge 1 --squash' 'pr merge 1 --auto' '-R o/r pr merge 1' 'pr --repo o/r merge 1' \
  'run rerun 1 --failed' 'workflow run deploy-ui.yml' 'workflow enable x.yml' 'workflow disable pr-tests.yml' \
  'repo edit --visibility private' 'repo delete o/r --yes' 'repo archive o/r' 'repo unarchive o/r' 'repo rename x' \
  'repo deploy-key add k.pub' 'repo deploy-key delete 1' 'repo autolink create A- u' 'repo autolink new A- u' \
  'repo autolink delete 1' 'secret set X' 'secret delete X' 'secret remove X' 'variable set X' 'variable delete X' \
  'variable remove X' 'alias set pm "pr merge"' 'alias import a.yml' 'auth token' 'auth status --show-token' 'auth status -t'
bash_is deny 'cd src && gh.exe pr merge 1'
bash_is deny 'echo 1 | xargs gh pr merge'
bash_is deny 'git credential fill'
all_are pass bash 'gh ' 'pr view 1' 'pr create --title x --body "gh pr merge 1"' 'pr checks 1 --watch' 'issue create --title x --body y' \
  'run view 1 --log-failed' 'run watch 1' 'workflow list' 'secret list' 'variable list' 'repo view' 'repo deploy-key list' \
  'alias list' 'auth status' 'help pr merge'
bash_is pass 'git commit -m "gh pr merge 1"'

# Every way to say that a call to the API is not a read
all_are deny bash 'gh api ' '-X PUT repos/o/r/pulls/1/merge' '-XPUT repos/o/r/pulls/1/merge' '-X=PUT repos/o/r/pulls/1/merge' \
  '--method PUT repos/o/r/pulls/1/merge' '--method=put repos/o/r/pulls/1/merge' 'repos/o/r/pulls/1/merge -f a=b' \
  'repos/o/r/pulls/1/merge -fa=b' 'repos/o/r/pulls/1/merge -F a=b' 'repos/o/r/pulls/1/merge --field a=b' \
  'repos/o/r/pulls/1/merge --field=a=b' 'repos/o/r/pulls/1/merge --raw-field a=b' 'repos/o/r/pulls/1/merge --input x.json' \
  '-H "Accept: x" --jq .a -X PUT /repos/o/r/pulls/1/merge?a=b' '-X PUT https://api.github.com/repos/o/r/pulls/1/merge' \
  '-X PUT repositories/1/pulls/1/merge' '-X PUT repos/{owner}/{repo}/pulls/1/merge' '-X PUT "repos/$REPO/pulls/1/merge"' \
  '-X PUT repos/$REPO/pulls/1/merge' '-X PUT repos/${REPO}/pulls/$n/merge' '-X POST "$url"' '-X POST $url' '-iX PUT repos/o/r/pulls/1/merge'

# Every address
all_are deny bash 'gh api -X POST repos/o/r/' pulls/1/merge-async merges dispatches dependabot/updates \
  dependabot/updates/multi-ecosystem-groups/x actions/workflows/x.yml/dispatches actions/jobs/1/rerun check-runs/1/rerequest \
  check-suites/1/rerequest actions/runs/1/rerun actions/runs/1/rerun-failed-jobs actions/runs/1/approve \
  actions/runs/1/pending_deployments actions/runs/1/deployment_protection_rule actions/workflows/x.yml/enable \
  actions/workflows/x.yml/disable branches/main/rename branches/main/protection branches/main/protection/enforce_admins \
  code-scanning/default-setup code-scanning/ai-scan code-quality/setup copilot/code-review/settings dependabot/runner-settings \
  actions/cache/retention-limit actions/cache/storage-limit rulesets rulesets/1 environments/dev hooks keys collaborators/x \
  invitations/1 autolinks topics transfer pages properties/values interaction-limits vulnerability-alerts automated-security-fixes \
  private-vulnerability-reporting immutable-releases actions/permissions actions/permissions/workflow actions/policies \
  actions/secrets/X actions/variables actions/oidc/customization/sub actions/runners/1 dependabot/secrets/X codespaces/secrets/X \
  agents/secrets/X agents/variables
bash_is deny 'gh api -X PATCH repos/o/r -f visibility=private'
all_are pass bash 'gh api ' repos/o/r/pulls/1 repos/o/r/pulls/1/merge repos/o/r/rulesets 'repos/{owner}/{repo}/rulesets' '"$url"' \
  '-X GET repos/o/r/rulesets -f per_page=5' '-X POST repos/o/r/issues -f title=rulesets' '-X POST repos/o/r/pulls -f title=x' \
  '-X POST "repos/$repo/security-advisories" --input -' '-X POST repos/o/r/issues/1/comments -f body=x' \
  '-X POST repos/o/r/pulls/1/reviews -f event=COMMENT' '-X DELETE repos/o/r/actions/caches/1'

# A variable or a command that stands for part of the address
all_are deny bash 'gh api ' '-X PATCH "repos/$REPO" -f visibility=private' '-X PATCH repos/${REPO} -f visibility=private' \
  '-X DELETE /repos/$REPO/' '-X PATCH repos/$(cat r) -f visibility=private' '-X PUT repos/$(gh repo view -q .x)/pulls/1/merge' \
  '-X PUT repos/o/r/pulls/$(gh pr view --json number -q .number)/merge' '-X PUT repos/o/r/pulls/`cat n`/merge' \
  'repos/o/r/actions/runs/$(cat id)/approve -X POST' 'repos/o/r/actions/runs/$(echo ")" | wc -c)/rerun --method=POST' \
  '-X POST "repos/o/r/actions/runs/$(gh api repos/o/r/actions/runs -q ".x[0].id")/rerun"' \
  '-X POST "repos/o/r/actions/runs/$(gh api repos/o/r/actions/runs -q .x[0].id)/rerun"' \
  '-X POST "repos/o/r/actions/runs/`cat a/id`/rerun"' '-X PUT "repos/o/r/pulls/$(echo $(cat a/n))/merge"'
all_are deny powershell 'gh api ' '-X PATCH "repos/$repo" -F allow_auto_merge=true' '-X POST repos/o/r/actions/runs/$($run.id)/rerun' \
  '-X PUT repos/o/r/pulls/$(gh pr view --json number -q .number)/merge'
all_are pass bash 'gh api ' 'repos/$REPO' 'repos/$(cat r)/pulls/1' 'repos/o/r/pulls/$(gh pr view --json number -q .number)/merge' \
  '-X POST repos/$(cat r)/issues -f title=x' '-X PATCH repos/$REPO/issues/$(cat n) -f state=closed'
bash_is deny 'echo $(gh pr merge 1)'
bash_is deny 'echo $(cat x) && gh pr merge 1'
bash_is deny 'echo `gh pr merge 1`'
bash_is pass 'echo $(gh pr view 1) $((1 + 2))'
bash_is pass $'x=$(cat <<\'EOF\'\n1) gh pr merge 1\nit\'s\nEOF\n)\ngh pr view 1'
bash_is deny $'x=$(cat <<\'EOF\'\n1) a\nit\'s\nEOF\n)\ngh pr merge 1'
bash_is deny 'gh api -X PUT repos/$(grep -m1 \" f)/pulls/1/merge'
# Quotes inside $(...) or `...` do not end the string around it, and a / inside ${...} is
# not part of the address.
for shell in bash powershell; do
  all_are deny "$shell" 'gh api ' '-X PUT "repos/o/r/pulls/$(gh pr list --json number --jq ".[0] | .number")/merge"' \
    '-X PUT "repos/o/r/pulls/$(gh pr list --search "head:x is:open" --json number -q .[0].number)/merge"' \
    '-X POST "repos/o/r/actions/runs/$(gh run list --workflow "PR tests" -q .[0].databaseId)/rerun"' \
    '-X PUT "repos/o/r/actions/workflows/$(gh workflow view "PR tests (a)" -q .id)/disable"' \
    '-X PUT "repos/o/r/pulls/$(echo "$(cat "a b")" ")")/merge"'
  all_are pass "$shell" 'gh api ' '"repos/o/r/pulls/$(gh pr list --search "head:x is:open" -q .[0].number)/files"' \
    '-X POST "repos/o/r/issues/$(gh issue list --search "a b" -q .[0].number)/comments" -f body=x'
  decide deny "$shell" command $'echo "$(\n# it\'s\necho a)" && gh pr merge 1'
done
all_are deny bash 'gh api ' '-X PUT repos/o/r/pulls/${url##*/}/merge' '-X PUT "repos/o/r/pulls/${url##*/}/merge"' \
  '-X POST "repos/o/r/actions/runs/${run_url##*/}/rerun"' '-X PUT "repos/${REPO_URL#https://github.com/}/pulls/1/merge"' \
  '-X PUT "repos/o/r/actions/workflows/${wf_url##*/}/disable"' '-X PATCH "repos/${URL#https://github.com/}" -f visibility=private' \
  '-X PUT "repos/o/r/pulls/${n:-${url##*/}}/merge"' '-X PUT "repos/o/r/contents/${p#*/}" -f content=x' \
  '-X POST "repos/o/r/actions/runs/`gh run list --workflow "PR tests" -q .[0].databaseId`/rerun"'
all_are pass bash 'gh api ' '"repos/o/r/pulls/${url##*/}/merge"' '-X POST "repos/o/r/issues/${url##*/}/comments" -f body=x'
bash_is deny 'echo "`gh pr merge 1`"'
bash_is deny 'echo "$(cat "a b")" && gh pr merge 1'
bash_is deny 'echo "$(case x in a) gh pr merge 1;; esac)"'
bash_is deny 'echo "$(unfinished" ; gh pr merge 1'
bash_is pass 'echo "`gh pr view 1`" "\`gh pr merge 1\`"'
bash_is pass $'git commit -m "$(cat <<\'EOF\'\nfix: say \"gh pr merge 1\" (by hand\nEOF\n)"'

# Words in front of a command
all_are deny powershell '' 'function M { return gh pr merge 1 }' 'Return gh pr merge 1' '($a, $b) = gh pr merge 1' \
  "Start-Process gh -ArgumentList 'pr merge 1' -Wait" "Start-Process gh -Wait -ArgumentList 'pr', 'merge', '1'" \
  "Start-Process -NoNewWindow -FilePath gh.exe -ArgumentList '-R o/r pr merge 1'" "Start-Process gh 'pr merge 1'" \
  "Start-Process gh -ArgumentList @('pr', 'merge', '1') -Wait" "saps gh -Args '-R','o/r','pr','merge','1'" \
  "\$p = Start-Process gh -WorkingDirectory src -PassThru -ArgumentList @('workflow','run','x.yml')" \
  'Start-Process pwsh -ArgumentList (gh pr merge 1)'
all_are deny bash 'echo 1 | xargs ' '-I % gh pr merge %' '-I PR gh pr merge PR' '-0 -P 2 -I % gh pr merge %' "-d , gh pr merge" \
  '-I{} gh pr merge {}'
all_are pass powershell '' 'function M { return gh pr view 1 }' "Start-Process gh -ArgumentList 'pr view 1' -Wait" 'return' \
  'Start-Process' 'Start-Process notepad README.md' "Start-Process dotnet -ArgumentList @('test', '--no-build') -Wait"
all_are pass bash '' 'echo 1 | xargs -I % gh pr view %' 'return 1' 'find . -name "*.cs" | xargs -I % grep -n x %'
# An option before the subcommand takes the next word as its value.
all_are deny bash 'gh ' 'secret --env dev set KEY --body x' 'secret --app actions set KEY' 'variable --env dev set KEY' \
  'pr --body x merge 1' 'workflow --ref main run x.yml' 'repo deploy-key --title x add k.pub' 'pr --body=x merge 1' '-R o/r pr -b x merge 1'
all_are pass bash 'gh ' 'pr --limit 1 list' 'secret --env dev list' 'pr --help' '--version'

# A gh command that could change something is refused when it cannot be read.
all_are deny bash 'gh ' '$cmd' '"$@"' 'pr $action 1' 'pr "${args[@]}"' 'secret "$verb" X' 'api -X PUT' 'api "${args[@]}"' \
  'api repos/o/r/pulls/1 "${args[@]}"' 'api -X POST "repos/o/r/$path"' 'api -X POST "repos/$REPO/$path"' 'api -X PUT "repos/o/r/pulls/1/$action"' \
  'api -X POST "repos/o/r/actions/runs/$id/$action"' 'api -X PUT "repos/$OWNER/$NAME/pulls/$n/$action"' 'api -X POST repos/o/r/git/$kind' \
  'api -X PUT "$API/repos/o/r/pulls/1/merge"' 'api -X POST "$BASE/$path"' 'api graphql -f "$field"'
bash_is deny '"$gh" pr merge 1'
ps_is   deny 'gh @options'
ps_is   deny 'gh api @options'
all_are deny bash '' 'sudo -u bob gh pr merge 1' 'env -u X gh pr merge 1' 'timeout -s KILL 60 gh pr merge 1' 'nice -n 5 gh pr merge 1' \
  'pwsh -NoProfile -Command gh pr merge 1' 'find . -name x -exec gh pr merge 1 \;'
all_are pass bash '' 'echo gh pr merge 1' 'grep -rn gh pr merge docs' 'nice -n 5 gh pr view 1' 'gh pr view "$n" "${args[@]}"' \
  'gh pr create --title x "${args[@]}"' 'gh issue list --assignee @me' 'gh browse $n'
all_are pass bash 'gh api ' '-X GET repos/o/r/pulls "${args[@]}"' '-X POST "repos/$OWNER/$NAME/issues" -f title=x' \
  '-X PATCH "repos/$OWNER/$NAME/issues/$n" -f state=closed' '-X PATCH "repos/$REPO/issues/$n" -f state=closed' \
  '-X POST "repos/$REPO/pulls/$n/comments" -f body=x' '-X DELETE "repos/o/r/pulls/comments/$id"' '-X DELETE "repos/o/r/actions/runs/$id"' \
  '-X POST "repos/{owner}/{repo}/issues/$n/labels" -f labels[]=x' '-X DELETE "repos/o/r/git/refs/heads/$branch"' '"repos/o/r/$path"' \
  '-X POST "$url/comments" -f body=x' '-X PATCH "repos/o/r/dependabot/alerts/$n" -f state=dismissed'

# Forms that Copilot found in its review of pull request 605
bash_is deny 'gh api -X PUT repos/o/r/pulls/${n:-${url##*/}}/merge'
bash_is deny 'echo ${x:-$(gh pr merge 1)}'
bash_is pass 'echo ${#args[@]} ${x:-${y}} && gh pr view 1'
bash_is deny 'echo ${#args[@]} && gh pr merge 1'
all_are deny bash 'gh api graphql ' '-f query=" $q"' '-f query="${q:-}"' '-f query="${q:-${r}}"' '-f query="mutation $body"' \
  '-f query="$kind { mergePullRequest(input:{}) { x } }"' '-f query="mutation { ${name}(input:{}) { x } }"'
all_are pass bash 'gh api graphql ' '-f query="query { repository(owner:\"$OWNER\", name:\"${REPO}\") { id } }"' "-f query='{viewer{login}}'" \
  '-f query="mutation { resolveReviewThread(input:{threadId:\"${id}\"}) { thread { id } } }"'
all_are deny powershell 'Start-Process ' "-FilePath:gh -ArgumentList:'pr merge 1'" "gh -ArgumentList:'pr merge 1' -Wait:\$true" \
  "-Wait:\$true gh -ArgumentList:'pr','merge','1'" "-F gh -A 'pr merge 1'" "gh -ArgumentList:@('pr', 'merge', '1')" \
  "gh -ErrorAction Stop -ArgumentList 'pr merge 1'" "gh -ArgumentList 'api -X PUT \"repos/o/r/pulls/1/merge\"' -Wait" \
  "gh -ArgumentList 'api', '-X', 'PUT', '\"repos/o/r/pulls/1/merge\"'" "gh -ArgumentList 'pr --body \"a b\" merge 1'" \
  "pwsh -ArgumentList '-NoProfile -Command \"gh pr merge 1\"'"
all_are pass powershell 'Start-Process ' "gh -ArgumentList 'pr create --title \"gh pr merge 1\"'" "-FilePath:gh -ArgumentList:'pr view 1'"
all_are deny bash 'xargs ' '--arg-file prs.txt gh pr merge' '--delimiter , gh pr merge' '--max-args 1 gh pr merge' '--arg-file=prs.txt gh pr merge'
# GraphQL
all_are deny bash 'gh api graphql ' "-f query='mutation{mergePullRequest(input:{}){clientMutationId}}'" \
  "-f query='mutation(\$i:ID!){enablePullRequestAutoMerge(input:{pullRequestId:\$i}){clientMutationId}}' -f i=1" \
  "--raw-field=query='mutation{enablePullRequestAgentMerge(input:{}){x}}'" "-f query='mutation{mergeBranch(input:{}){x}}'" \
  "-f query='mutation{enqueuePullRequest(input:{}){x}}'" "-f query='mutation{approveDeployments(input:{}){x}}'" \
  "-f query='mutation{rerequestCheckSuite(input:{}){x}}'" "-f query='mutation{updateRepositoryRuleset(input:{}){x}}'" \
  "-f query='mutation{deleteBranchProtectionRule(input:{}){x}}'" "-f query='mutation{createEnvironment(input:{}){x}}'" \
  "-f query='mutation{updateEnvironment(input:{}){x}}'" "-f query='mutation{deleteEnvironment(input:{}){x}}'" \
  "-f query='mutation{pinEnvironment(input:{}){x}}'" "-f query='mutation{reorderEnvironment(input:{}){x}}'" \
  "-f query='mutation{updateRepository(input:{}){x}}'" "-f query='mutation{unarchiveRepository(input:{}){x}}'" \
  "-f query='mutation{updateTopics(input:{}){x}}'" "-f query='mutation{setRepositoryInteractionLimit(input:{}){x}}'" \
  "-f query='mutation{setRepositoryCustomPropertyValues(input:{}){x}}'" \
  '-F query=@q.graphql' '--input q.json' '-f query="$q"' '-f query=$q' '-f query=${q}' '-f query="$(cat q)"' '-f query=$(cat q)' \
  '-f query=`cat q`' '-f query="`cat q`"'
bash_is deny "gh api /graphql -f query='mutation{mergePullRequest(input:{}){x}}'"
all_are pass bash 'gh api graphql ' "-f query='query(\$n:Int!){repository(owner:\"o\",name:\"r\"){ref(qualifiedName:\"x\"){branchProtectionRule{id}}}}' -F n=1" \
  "-f query='mutation{createIssue(input:{title:\"production environment\"}){issue{id}}}'" \
  "-f query='mutation{resolveReviewThread(input:{threadId:\"x\"}){thread{isResolved}}}'"

# Other tools that can call the API
all_are deny bash '' 'curl -X PUT https://api.github.com/repos/o/r/pulls/1/merge' 'curl -sXPUT https://API.github.com/x' \
  'curl --request=PUT https://api.github.com/x' 'curl https://api.github.com/graphql -d @q.json' 'curl -d@q.json https://api.github.com/graphql' \
  'curl --data-raw x https://api.github.com/x' 'curl --json x https://api.github.com/x' 'curl -T f https://api.github.com/x' \
  'wget --method=PUT https://api.github.com/x' 'wget --post-data=x https://api.github.com/x'
for tool in Invoke-RestMethod irm Invoke-WebRequest iwr; do
  ps_is deny "$tool -Method Put -Uri https://api.github.com/repos/o/r/pulls/1/merge"
  ps_is deny "$tool https://api.github.com/x -Body \$b"
done
ps_is deny 'irm -Method:Post https://api.github.com/x'
ps_is deny 'irm -CustomMethod Put https://api.github.com/x'
ps_is deny 'irm -Method Put -Headers @{ Accept = "}"; A = @{} } -Uri https://api.github.com/x'
ps_is deny 'irm http://localhost/x -Body @{ a = $(gh pr merge 1) }'
ps_is pass 'irm -Headers @{ Accept = "x" } -Uri https://api.github.com/x'
ps_is deny 'irm -me Post https://api.github.com/x'
all_are pass bash '' 'curl -s https://api.github.com/repos/o/r/pulls/1' 'curl -X GET https://api.github.com/x' 'curl -I https://api.github.com/x' \
  'curl -G -d per_page=5 https://api.github.com/x' 'curl -X POST http://localhost:5000/x -d y' 'wget https://api.github.com/x' \
  'curl -H "Accept: x" -fsSL -o out.json https://api.github.com/x'
ps_is pass 'Invoke-RestMethod https://api.github.com/repos/o/r/pulls/1'
ps_is pass 'irm -Method Get -Uri https://api.github.com/x'
ps_is pass 'irm -Method Post -Uri http://localhost:5000/x -Body $b'

# PowerShell saves the result of a command
all_are deny powershell '' '$x = gh pr merge 1' '$x=gh pr merge 1' '[string]$x = gh pr merge 1' '[string]$x=gh pr merge 1' \
  '[string] $x = gh pr merge 1' '$script:x = gh pr merge 1' '$x += gh pr merge 1' '$x+=gh pr merge 1' '$x.y = gh pr merge 1' \
  '$x = & gh pr merge 1' '$x = irm -Method Put https://api.github.com/x'
all_are deny powershell '' '$a, $b = gh pr merge 1' '$a,$b = gh pr merge 1' '$a , $b = gh pr merge 1' '$a ,$b=gh pr merge 1' \
  '[string]$a, $b, $c = gh pr merge 1'
all_are deny powershell '' '[string[]]$x = gh pr merge 1' '[string[]] $x = gh pr merge 1' '[string[]]$x=gh pr merge 1' \
  '[Collections.Generic.List[string]]$x = gh pr merge 1'
all_are pass powershell '' '[string[]]$x = gh pr view 1' '[string[]]$x = "gh pr merge 1"'
all_are pass powershell '' '$a, $b = gh pr view 1' '$a, $b = "gh pr merge 1", 2' '$a, $b' '$a,' '$a ,'
ps_is ask  '$x = az containerapp delete -n x -g y'
all_are pass powershell '' '$x = "gh pr merge 1"' '$x="gh pr merge 1"' '$x = gh pr view 1' '$x = az containerapp show -n x -g y' '$x = 1'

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

# Every workflow, and the folder that holds them
all_are ask bash '' 'echo x >> .github/workflows/pr-tests.yml' "sed -i 's/a/b/' .github/workflows/pr-tests.yml" \
  'rm .github/workflows/pr-tests.yml' 'git rm .github/workflows/pr-tests.yml' 'rm -rf .github/workflows' 'rm -rf .github' \
  'rm -rf .github/' 'rm -rf .github/*' 'git rm -r .github' 'git rm -r docs .github' 'git mv .github old' 'mv .github old' \
  'cd .github && rm -rf workflows' 'gh api -X PUT repos/o/r/contents/.github/workflows/pr-tests.yml -f content=x' \
  'gh api -X DELETE repos/o/r/contents/.github%2Fworkflows%2Fpr-tests.yml' 'gh api -X PUT repos/$REPO/contents/.github/workflows/x.yml'
all_are ask bash '' 'curl -o .github/workflows/x.yml https://example.com/x' 'curl -fsSLo .github/workflows/x.yml https://example.com/x' \
  'curl https://example.com/x --output .github/workflows/x.yml' 'curl --output-dir .github/workflows -O https://example.com/x.yml' \
  'wget -O .github/workflows/x.yml https://example.com/x' 'wget -qO.github/workflows/x.yml https://example.com/x' \
  'wget --output-document=.github/workflows/x.yml https://example.com/x' 'wget -P .github/workflows https://example.com/x.yml' \
  'perl -pi -e s/a/b/ .github/workflows/x.yml' 'perl -i.bak -pe s/a/b/ .github/workflows/x.yml' \
  'perl -0777 -pi -e s/a/b/ .github/workflows/x.yml' 'sed -Ei s/a/b/ .github/workflows/x.yml'
all_are ask powershell '' 'iwr https://example.com/x -OutFile .github\workflows\x.yml' 'irm -OutFile:.github/workflows/x.yml https://example.com/x'
all_are pass bash '' 'curl -o x.yml https://example.com/.github/workflows/x.yml' 'curl -s https://example.com/x > /dev/null' \
  'wget -qO- https://example.com/.github/workflows/x.yml' 'perl -ne print .github/workflows/x.yml' 'perl -pe s/a/b/ .github/workflows/x.yml' \
  'perl -pi -e s/x/.github/workflows/ README.md' 'sed -En s/a/b/p .github/workflows/x.yml'
all_are ask bash '' 'git -C .github rm -r workflows' 'git -C .github mv workflows old' 'git -C .github -C workflows rm x.yml' \
  'git --work-tree .github rm -r workflows' 'git --work-tree=.github rm -r workflows' 'git -C src/.. rm -r .github' \
  "perl -pi -e's/a/b/' .github/workflows/x.yml" "sed -i -e's/a/b/' .github/workflows/x.yml" "sed -ne p -i .github/workflows/x.yml" \
  'sed -i -fscript.sed .github/workflows/x.yml' "sed --expression='s/a/b/' -i .github/workflows/x.yml" "sed -i '' 's/a/b/' .github/workflows/x.yml" \
  "perl -i -pE 's/a/b/' .github/workflows/x.yml" "perl -Ilib -pi.bak -e 's/a/b/' .github/workflows/x.yml" 'perl -i fix.pl .github/workflows/x.yml' \
  'mv -t old .github' 'mv -vt old .github' 'mv --target-directory old .github' 'mv --target-directory=old .github' \
  'mv -t .github/workflows x.yml' 'cp -t .github/workflows x.yml' 'cp --target-directory=.github/workflows x.yml' \
  'rm -rf .github/**' 'rm -rf .github/**/*' 'rm -rf .github/*/**'
all_are pass bash '' 'git -C .github rm dependabot.yml' 'git -C src rm -r workflows' 'git -C .github/workflows log' 'cp -t /tmp .github/workflows/x.yml' \
  "perl -pe's/a/b/' .github/workflows/x.yml" "sed -e's/a/b/' .github/workflows/x.yml" "sed -i -e's#.github/workflows/x#y#' README.md" \
  "perl -Ilib -ne print .github/workflows/x.yml" 'mv -t .github notes.md'
all_are deny bash 'gh api ' '-X PUT "repos/o/r/contents/$path" -f content=x' '-X PUT repos/o/r/contents/$path -f content=x' \
  '-X DELETE "repos/o/r/contents/.github/$f" -f sha=x' '-X PUT repos/o/r/contents/$(cat p) -f content=x' \
  '-X PUT "repos/$REPO/contents/${path}" -f content=x'
all_are pass bash 'gh api ' '"repos/o/r/contents/$path"' '-X PUT repos/$REPO/contents/docs/a.md -f content=x'
all_are ask powershell '' 'Remove-Item .github -Recurse' 'Remove-Item .github\workflows\pr-tests.yml' 'Move-Item .github old' \
  'Rename-Item .github old' 'Move-Item -Path .github -Destination old'
bash_is deny "gh api graphql -f query='mutation{createCommitOnBranch(input:{}){commit{oid}}}'"
bash_is deny 'gh api -X POST repos/o/r/git/trees --input tree.json'
all_are pass bash '' 'cat .github/workflows/pr-tests.yml' 'git add .github/workflows/pr-tests.yml' 'cp -r .github /tmp/copy' \
  'mv notes.md .github/' 'git mv notes.md .github/' 'rm .github/dependabot.yml' 'ls .github/workflows > /tmp/list' \
  'gh api repos/o/r/contents/.github/workflows/pr-tests.yml' 'gh api repos/o/r/git/trees/main' \
  'gh api -X PUT repos/o/r/contents/README.md -f content=x'

# --- Editing guarded files ---
edit_is ask  "$REPO/infra/core/main.bicep"
edit_is ask  "$REPO/infra/apps/../core/main.bicep"
edit_is ask  'C:\repo\biotrackr\infra\core\main.bicep'
edit_is ask  "$REPO/.github/workflows/deploy-ui.yml"
edit_is ask  "$REPO/.github/hooks/scripts/guardrails.sh"
decide  ask  create path "$REPO/.github/workflows/new.yml"
decide  ask  apply_patch input $'*** Begin Patch\n*** Delete File: .github/workflows/pr-tests.yml\n*** End Patch'
decide  ask  create path "$REPO/.github/hooks/other.json"
decide  ask  str_replace_editor path "$REPO/infra/core/main.bicep" string
decide  ask  apply_patch input $'*** Begin Patch\n*** Update File: README.md\n@@\n-a\n+b\n*** Update File: infra/core/main.bicep\n@@\n-a\n+b\n*** End Patch'
edit_is pass "$REPO/infra/apps/ui/main.bicep"
edit_is pass "$REPO/infra/modules/monitoring/budget.bicep"
edit_is pass "$REPO/.github/dependabot.yml"
edit_is ask  "$REPO/.github/workflows/pr-tests.yml"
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

# --- GitHub tools ---
# github_is <expected> <tool> <arguments as JSON>
# The name of the server can come first, and the arguments can be a string holding JSON.
github_is() {
  local name args
  json_escape "$REPO"; local cwd="$REPLY"
  json_escape "$3"
  for name in "github-$2" "github-mcp-server-$2" "$2"; do
    for args in "$3" "\"$REPLY\""; do
      check "$1" "$name: $args" "{\"cwd\":\"$cwd\",\"toolName\":\"$name\",\"toolArgs\":$args}"
    done
  done
}
github_is deny merge_pull_request '{"owner":"o","repo":"r","pullNumber":1}'
github_is deny delete_repository '{"owner":"o","repo":"r"}'
github_is deny actions_run_trigger '{"method":"run_workflow","workflow_id":"deploy-ui.yml","ref":"main"}'
github_is deny actions_run_trigger '{"method":"rerun_failed_jobs","run_id":1}'
github_is pass actions_run_trigger '{"method":"cancel_workflow_run","run_id":1}'
github_is pass actions_run_trigger '{"method":"delete_workflow_run_logs","run_id":1}'
github_is deny run_artifact_action '{"artifact":"a","actionId":"squashMerge"}'
github_is pass run_artifact_action '{"artifact":"a","actionId":"markReady"}'
github_is deny set_artifact_automation '{"artifact":"a","values":{"fixCI":true,"merge":true}}'
github_is deny set_artifact_automation '{"artifact":"a","values":{"merge":"ifUnchanged"}}'
github_is pass set_artifact_automation '{"artifact":"a","values":{"fixCI":true}}'
github_is pass set_artifact_automation '{"artifact":"a","values":{"merge":"never"}}'
github_is pass set_artifact_automation '{"artifact":"a","values":{"merge":false}}'
github_is ask  create_or_update_file '{"path":".github/workflows/pr-tests.yml","content":"x"}'
github_is pass create_or_update_file '{"path":"README.md","content":".github/workflows/x.yml"}'
github_is ask  delete_file '{"path":".github/workflows/pr-tests.yml"}'
github_is ask  push_files '{"files":[{"path":"README.md","content":"x"},{"path":"infra/core/main.bicep","content":"x"}]}'
github_is pass push_files '{"files":[{"path":"README.md","content":"x"}]}'
github_is ask  push_files '{"branch":"x"}'
github_is ask  delete_file '{"branch":"x"}'
github_is ask  run_artifact_action '{"artifact":"a"}'

# Copilot only runs the guardrail for tools whose whole name matches this.
MATCHER="^($(sed -n 's/.*"matcher": *"\(.*\)".*/\1/p' .github/hooks/guardrails.json))$"
# matches <yes|no> <tool>...
matches() {
  local expected="$1" tool actual
  shift
  for tool in "$@"; do
    actual=no; if printf '%s\n' "$tool" | grep -qE "$MATCHER"; then actual=yes; fi
    if [[ "$actual" == "$expected" ]]; then
      PASSED=$(( PASSED + 1 ))
    else
      FAILED=$(( FAILED + 1 ))
      echo "FAILED: matcher in guardrails.json, tool $tool: expected $expected, got $actual. Without a match, the guardrail never runs for that tool." >&2
    fi
  done
}
matches yes bash powershell edit create str_replace_editor apply_patch
for tool in merge_pull_request delete_repository actions_run_trigger run_artifact_action set_artifact_automation \
  create_or_update_file delete_file push_files; do
  matches yes "$tool" "github-$tool" "github-mcp-server-$tool" "github/$tool"
done
matches no view grep web_fetch github-pull_request_read github-create_pull_request github-issue_write add_artifact_or_reference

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
