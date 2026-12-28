#!/usr/bin/env bash
# Copilot guardrail: runs before Copilot uses a shell or edits a file.
#
# Reads the tool call as JSON on stdin and prints one decision:
#   nothing  carry on as normal
#   ask      the owner decides, but only with --can-ask; otherwise deny
#   deny     refused, with a reason that tells the agent what to do instead
#
# The cloud agent ignores "ask" and runs the command, whatever the GitHub docs
# say (tested 2026-12-24, #561). So only the Windows entry in guardrails.json,
# which the cloud never uses, passes --can-ask.
#
# It reads the text of a command, so a command hidden in a script gets past it.
# CI and the `dev` approval are the real protection. If this script crashes,
# Copilot refuses the call. If it times out, Copilot allows it.
#
# With --only-security-notes, edits are refused outside the two private folders for
# threat models and security plans, and so is every command. Calls to Copilot's own
# agents and to plugin agents are refused too, because they do not know the rules here.
# The security-engineer agent file passes it.
#
# On Windows, guardrails.json starts this through a git alias, because plain
# `bash` in PowerShell opens WSL.
#
# Test: bash .github/hooks/scripts/guardrails.test.sh

# The $ names in single quotes are text to match, not variables.
# shellcheck disable=SC2016,SC2088
set -uo pipefail

ASK_REASON=""
ASK_DECISION="deny"
ONLY_NOTES=0
for option in "$@"; do
  case "$option" in
    --can-ask) ASK_DECISION="ask" ;;
    --only-security-notes) ONLY_NOTES=1 ;;
  esac
done
readonly ASK_DECISION ONLY_NOTES
readonly OWN_REVIEW="Do the review yourself. This agent may only call the engineer agents of this repository, and only to have a fix made. Copilot's own agents do not know the rules here."
readonly NOTES_ONLY="This agent may only write to docs/scratch/threat-models/ and docs/scratch/security-plans/. Describe the change, and hand it to the engineer agent for that area."

deny() {
  printf '{"permissionDecision":"deny","permissionDecisionReason":"%s"}\n' "$1"
  exit 0
}

ask() {
  [[ -n "$ASK_REASON" ]] || ASK_REASON="$1"
}

# --- Read the tool call --------------------------------------------------------
# Turns the JSON into lines of fields separated by \037, without needing jq:
#   cwd <dir>      path <file being edited>
#   write <file>   a file that a command redirects its output into
#   seg <word>...  one simple command, with quotes removed, then an end marker
#   enter, leave   the start and end of a child shell
#   bad            the call could not be read
# A quoted string stays one word, so a commit message that mentions --no-verify
# is not mistaken for the flag.
PARSER='
function skip_space() { while (P <= L && substr(J, P, 1) ~ /[ \t\r\n]/) P++ }

function hex(s,   i, v) {
  v = 0
  for (i = 1; i <= length(s); i++)
    v = v * 16 + index("0123456789abcdef", tolower(substr(s, i, 1))) - 1
  return v
}

function json_string(   out, chunk, c, v) {
  P++
  while (P <= L) {
    chunk = substr(J, P, 256)
    if (!match(chunk, /["\\]/)) { out = out chunk; P += length(chunk); continue }
    out = out substr(chunk, 1, RSTART - 1)
    P += RSTART - 1
    if (substr(J, P, 1) == "\"") { P++; return out }
    c = substr(J, P + 1, 1)
    P += 2
    if (c == "n") out = out "\n"
    else if (c == "t") out = out "\t"
    else if (c == "r") out = out "\r"
    else if (c == "b" || c == "f") out = out " "
    else if (c == "u") {
      v = hex(substr(J, P, 4)); P += 4
      out = out ((v > 0 && v < 128) ? sprintf("%c", v) : "?")
    }
    else out = out c
  }
  BAD = 1
  return out
}

function json_value(path,   c, key, n, close_char) {
  skip_space()
  c = substr(J, P, 1)
  if (c == "\"") { V[path] = json_string(); return }
  if (c == "{" || c == "[") {
    close_char = (c == "{") ? "}" : "]"
    P++; skip_space(); n = 0
    if (substr(J, P, 1) == close_char) { P++; return }
    while (P <= L && !BAD) {
      skip_space()
      if (c == "{") {
        if (substr(J, P, 1) != "\"") { BAD = 1; return }
        key = json_string(); skip_space()
        if (substr(J, P, 1) != ":") { BAD = 1; return }
        P++
      } else key = n++
      json_value(path "/" key)
      skip_space()
      if (substr(J, P, 1) == close_char) { P++; return }
      if (substr(J, P, 1) != ",") { BAD = 1; return }
      P++
    }
    BAD = 1
    return
  }
  if (match(substr(J, P, 64), /^[-+.0-9A-Za-z]+/)) P += RLENGTH
  else BAD = 1
}

function parse(text, path) { J = text; L = length(J); P = 1; BAD = 0; json_value(path) }

function emit(kind, text) { gsub(/[\n\r\037]/, " ", text); print kind "\037" text }

function shell_kind(word) {
  word = tolower(word); gsub(/\\/, "/", word); sub(/^.*\//, "", word); sub(/\.exe$/, "", word)
  if (word ~ /^(bash|sh|zsh|dash|eval|wsl)$/) return "bash"
  if (word ~ /^(pwsh|powershell|invoke-expression|iex|cmd)$/) return "ps"
  return ""
}

function add(T, count, word) {
  if (REDIRECT) { REDIRECT = 0; emit("write", word); return count }
  T[++count] = word
  return count
}

function split_child(s, ps, depth, keeps_folder,   saved) {
  saved = REDIRECT; REDIRECT = 0
  if (!keeps_folder) print "enter"
  split_commands(s, ps, depth)
  if (!keeps_folder) print "leave"
  REDIRECT = saved
}

# Prints one simple command, then looks inside anything handed to another shell.
function flush(T, count, depth,   i, j, word, line, kind, name) {
  REDIRECT = 0
  if (!count) return
  line = "seg"
  for (i = 1; i <= count; i++) {
    word = T[i]; gsub(/[\n\r\037]/, " ", word)
    line = line "\037" word
  }
  print line "\037end"
  kind = ""
  for (i = 1; i <= count; i++) {
    if (kind != "" && T[i] ~ /[ \t\n;]/ && depth < 4)
      split_child(T[i], kind == "ps", depth + 1, name ~ /(eval|iex|invoke-expression)$/)
    else if (kind != "" && name ~ /cmd(\.exe)?$/ && tolower(T[i]) ~ /^\/[ck]$/ && i < count) {
      line = "seg"
      for (j = i + 1; j <= count; j++) { word = T[j]; gsub(/[\n\r\037]/, " ", word); line = line "\037" word }
      print "enter"; print line "\037end"; print "leave"
    }
    else if (shell_kind(T[i]) != "") { kind = shell_kind(T[i]); name = tolower(T[i]) }
  }
}

function split_commands(s, ps, depth,   n, i, c, d, q, e, word, has, count, T, inner, end_word) {
  n = length(s); i = 1; word = ""; has = 0; count = 0; end_word = ""
  while (i <= n) {
    c = substr(s, i, 1); d = substr(s, i + 1, 1)

    if (ps && c == "`") {
      if (d == "\r") i += 3
      else { if (d != "\n") { word = word d; has = 1 } i += 2 }
      continue
    }
    if (!ps && c == "\\" && d == "\n") { i += 2; continue }
    if (!ps && c == "\\" && d ~ /["$`\\ \047]/) { word = word d; has = 1; i += 2; continue }

    # PowerShell here-string
    if (ps && c == "@" && (d == "\047" || d == "\"") && substr(s, i + 2, 2) ~ /^\r?\n/) {
      q = index(substr(s, i + 2), "\n" d "@")
      if (q) { word = word substr(s, i + 2, q - 1); has = 1; i += q + 4; continue }
    }

    if (c == "\047") {
      q = index(substr(s, i + 1), "\047")
      if (!q) q = n - i + 1
      word = word substr(s, i + 1, q - 1); has = 1; i += q + 1
      continue
    }

    if (c == "\"") {
      i++; has = 1; inner = ""; e = ps ? "`" : "\\"
      while (i <= n) {
        c = substr(s, i, 1); d = substr(s, i + 1, 1)
        if (c == "\"") { i++; break }
        if (c == e && d ~ /["$`\\]/) { inner = inner d; i += 2; continue }
        inner = inner c; i++
      }
      word = word inner
      q = index(inner, "$(")
      if (q && depth < 4) split_child(substr(inner, q + 2), ps, depth + 1, ps)
      continue
    }

    if (c == "#" && !has) {
      q = index(substr(s, i), "\n")
      if (!q) break
      i += q - 1
      continue
    }

    if (c == "$" && d == "{") {
      q = index(substr(s, i), "}")
      if (q) { word = word substr(s, i, q); has = 1; i += q; continue }
    }

    # Bash here-document: remember the end word, read the body at the newline.
    if (!ps && c == "<" && d == "<" && substr(s, i + 2, 1) != "<" &&
        match(substr(s, i, 80), /^<<-?[ \t]*["\047]?[A-Za-z_][A-Za-z0-9_]*["\047]?/)) {
      end_word = substr(s, i, RLENGTH); i += RLENGTH
      gsub(/[^A-Za-z0-9_]/, "", end_word)
      if (has) { count = add(T, count, word); word = ""; has = 0 }
      continue
    }

    # The number in 2> is not an argument.
    if (c == ">" && word ~ /^[0-9]$/) { word = ""; has = 0 }

    if ((c == ">" && d == "&") || (c == "&" && d == ">")) {
      if (has) { count = add(T, count, word); word = ""; has = 0 }
      i += 2
      if (c == "&") REDIRECT = 1
      else if (substr(s, i, 1) ~ /[-0-9]/) i++
      continue
    }

    if (c ~ /[ \t\r<>]/) {
      if (has) { count = add(T, count, word); word = ""; has = 0 }
      i++
      if (c == ">") { REDIRECT = 1; if (d == "|") i++ }
      continue
    }

    if (c ~ /[;|&\n(){}`]/) {
      if (has) { count = add(T, count, word); word = ""; has = 0 }
      i++
      if (c == "\n" && end_word != "") {
        inner = ""
        while (i <= n) {
          q = index(substr(s, i), "\n")
          e = q ? substr(s, i, q - 1) : substr(s, i)
          i = q ? i + q : n + 1
          d = e; gsub(/[ \t\r]/, "", d)
          if (d == end_word) break
          inner = inner e "\n"
        }
        T[++count] = inner; end_word = ""
      }
      flush(T, count, depth); count = 0
      if (!ps && c == "(") print "enter"
      if (!ps && c == ")") print "leave"
      continue
    }

    word = word c; has = 1; i++
  }
  if (has) count = add(T, count, word)
  flush(T, count, depth)
}

{ RAW = RAW (NR > 1 ? "\n" : "") $0 }

END {
  parse(substr(RAW, index(RAW, "{")), "")
  if (BAD || !("/toolName" in V)) { print "bad"; exit }
  tool = V["/toolName"]
  emit("cwd", V["/cwd"])

  # toolArgs is an object, or a string that holds JSON, or raw patch text.
  raw = V["/toolArgs"]
  if (raw ~ /^[ \t\r\n]*\{/) parse(raw, "/toolArgs")

  if (tool == "bash" || tool == "powershell") {
    if (V["/toolArgs/command"] == "") { print "bad"; exit }
    split_commands(V["/toolArgs/command"], tool == "powershell", 0)
  } else if (tool == "apply_patch") {
    text = raw
    for (key in V) if (key ~ /^\/toolArgs\//) text = text "\n" V[key]
    count = split(text, lines, "\n"); found = 0
    for (i = 1; i <= count; i++)
      if (sub(/^\*\*\* (Update File|Add File|Delete File|Move to): */, "", lines[i])) {
        emit("path", lines[i]); found = 1
      }
    if (!found) print "bad"
  } else if (tool == "edit" || tool == "create" || tool == "str_replace_editor") {
    if (V["/toolArgs/path"] == "") { print "bad"; exit }
    emit("path", V["/toolArgs/path"])
  } else if (tool == "task") {
    emit("agent", V["/toolArgs/agent_type"])
  }
}
'

# --- Paths ---------------------------------------------------------------------

# Sets REPLY to an absolute, lowercase path in /c/... form. The root is "".
# With EXACT=1 it keeps the case, because Linux has a different folder for each spelling.
canonical() {
  local path="${1//\\//}" base="${2:-}" part
  local -a parts=() kept=()
  [[ -n "${EXACT:-}" ]] || path="${path,,}"
  if [[ "$path" =~ ^(/mnt/)?([a-zA-Z]):?(/.*)?$ && ( "$path" == ?:* || "$path" == /mnt/* ) ]]; then
    path="/${BASH_REMATCH[2]}${BASH_REMATCH[3]}"
  fi
  [[ "$path" == /* ]] || path="$base/$path"
  IFS=/ read -ra parts <<< "$path"
  for part in "${parts[@]}"; do
    case "$part" in
      ''|.) ;;
      ..) if (( ${#kept[@]} )); then unset "kept[$(( ${#kept[@]} - 1 ))]"; fi ;;
      *) kept+=("$part") ;;
    esac
  done
  REPLY=""
  for part in ${kept[@]+"${kept[@]}"}; do REPLY+="/$part"; done
}

# `pwd -W` gives the Windows path in Git Bash and fails elsewhere.
SCRIPT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && { pwd -W 2>/dev/null || pwd; })"
canonical "$SCRIPT_ROOT"; REPO="$REPLY"
canonical "${HOME:-/root}"; HOME_DIR="$REPLY"
CURRENT="$REPO"
EXACT=1 canonical "$SCRIPT_ROOT"; EXACT_CURRENT="$REPLY"

# Replaces the usual names for home and the current folder. Fails when the path
# still depends on a variable this script cannot know.
resolve() {
  local path="${1//\\//}" lower
  lower="${path,,}"
  case "$lower" in
    '~'|'~/'*)                                 path="$HOME_DIR${path:1}" ;;
    '$home'|'$home/'*)                         path="$HOME_DIR${path:5}" ;;
    '${home}'|'${home}/'*)                     path="$HOME_DIR${path:7}" ;;
    '$env:userprofile'|'$env:userprofile/'*)   path="$HOME_DIR${path:16}" ;;
    '%userprofile%'|'%userprofile%/'*)         path="$HOME_DIR${path:13}" ;;
    '$pwd'|'$pwd/'*)                           path="$CURRENT${path:4}" ;;
    '${pwd}'|'${pwd}/'*)                       path="$CURRENT${path:6}" ;;
  esac
  [[ "$path" != *['$%']* ]] || return 1
  canonical "$path" "$CURRENT"
}

# Used for edits, and for commands that write to or delete a file.
check_path() {
  canonical "$1" "$CURRENT"
  if (( ONLY_NOTES )); then
    [[ "$REPLY" == "$REPO"/* ]] || deny "$NOTES_ONLY"
    # Git ignores docs/scratch/ and not DOCS/scratch/, so the case has to match here.
    EXACT=1 canonical "$1" "$EXACT_CURRENT"
    case "${REPLY:${#REPO}}" in
      /docs/scratch/threat-models/?*|/docs/scratch/security-plans/?*) return ;;
      *) deny "$NOTES_ONLY" ;;
    esac
  fi
  case "$REPLY/" in
    */.github/workflows/deploy-*)
      ask "This edits a deploy workflow, which needs the owner to agree first. If you cannot ask, leave the file alone and describe the change in the pull request." ;;
    */infra/core/*)
      ask "This edits the shared Azure infrastructure, which needs the owner to agree first. If you cannot ask, leave the file alone and describe the change in the pull request." ;;
    */.github/hooks/*)
      ask "This edits the Copilot guardrail itself, which needs the owner to agree first." ;;
  esac
}

# --- Commands ------------------------------------------------------------------

readonly BYPASS="Do not bypass the git hooks. Fix what they report, then check with: bash scripts/verify.sh"

check_git() {
  local sub="" word lower i
  local -a args=("$@")

  for (( i = 0; i < ${#args[@]}; i++ )); do
    word="${args[i]}"; lower="${word,,}"
    case "$word" in
      -c)
        lower="${args[i+1]:-}"; lower="${lower,,}"
        [[ "$lower" != core.hookspath=* || "$lower" == core.hookspath=.githooks ]] || deny "$BYPASS"
        i=$(( i + 1 )) ;;
      -C|--git-dir|--work-tree|--namespace) i=$(( i + 1 )) ;;
      -*) ;;
      *) sub="$lower"; break ;;
    esac
  done
  args=("${args[@]:i+1}")

  case "$sub" in
    config)
      local reading=0 setting=0 has_value=0 value=""
      for (( i = 0; i < ${#args[@]}; i++ )); do
        lower="${args[i],,}"
        case "$lower" in
          get|--get|--get-all|list|--list|-l) reading=1 ;;
          core.hookspath)
            setting=1; value="${args[i+1]:-}"
            if (( i + 1 < ${#args[@]} )); then has_value=1; fi ;;
        esac
      done
      if (( setting && ! reading )); then
        for word in "${args[@]}"; do
          case "${word,,}" in unset|--unset|--unset-all) deny "$BYPASS" ;; esac
        done
        (( ! has_value )) || [[ "$value" == .githooks || "$value" == ./.githooks ]] || deny "$BYPASS"
      fi
      ;;
    rm|mv) check_writes git "${args[@]}" ;;
    commit|push|merge|am|rebase)
      for (( i = 0; i < ${#args[@]}; i++ )); do
        word="${args[i]}"
        case "$word" in
          --) break ;;
          --no-veri*) deny "$BYPASS" ;;
          --message|--file|--author|--date|--template|--trailer|--push-option|--strategy|--strategy-option|--onto)
            i=$(( i + 1 )); continue ;;
        esac
        if [[ "$sub" == commit ]]; then
          [[ ! "$word" =~ ^-[aeiopqsvz]*n ]] || deny "$BYPASS"
          [[ ! "$word" =~ ^-[aeiopqsvz]*[mFCct]$ ]] || i=$(( i + 1 ))
        elif [[ "$sub" == push ]]; then
          if [[ "$word" == --force* || "$word" == --mirror || "$word" == +* || "$word" =~ ^-[46dnquv]*f ]]; then
            deny "Force pushing is blocked because it can erase commits. Add a new commit, or ask the owner to force push."
          fi
          [[ "$word" != -o ]] || i=$(( i + 1 ))
        fi
      done
      ;;
  esac
}

# Lets through commands that only read, except those that print a secret.
check_azure() {
  local tool="$1" word verb="" sensitive=0 method=""
  shift
  local -a names=()
  local options=0
  while (( $# )); do
    word="${1,,}"
    case "$word" in
      -h|--help|--version) return 0 ;;
      --method|-m) method="${2:-}"; method="${method,,}"; options=1 ;;
      --method=*) method="${word#*=}"; options=1 ;;
      -*) options=1 ;;
      *) (( options )) || names+=("$word") ;;
    esac
    shift
  done
  (( ${#names[@]} )) || return 0
  verb="${names[${#names[@]}-1]}"

  for word in "${names[@]}"; do
    case "$word" in
      *secret*|*key|*keys|*credential*|*token*|*connection-string*|*password*|*publishing*|appsettings|get-values)
        sensitive=1 ;;
    esac
  done

  if [[ "$tool" == az ]]; then
    case "${names[0]}" in
      bicep) [[ "$verb" == publish* ]] || return 0 ;;
      version|find) return 0 ;;
      rest) [[ -n "$method" && "$method" != get ]] || return 0 ;;
    esac
  fi
  if (( ! sensitive )); then
    case "$verb" in
      show|show-*|list|list-*|query|exists|what-if|validate|version|get|get-*) return 0 ;;
    esac
  fi
  ask "This can change Azure or show a secret, so the owner decides. If you cannot ask, stop here: deployments run from GitHub Actions after a merge."
}

# Checks the files a command would change. Copying only changes the last one.
check_writes() {
  local name="$1" word in_place=0 script_given=0 destination=""
  local -a files=() pieces=()
  shift
  while (( $# )); do
    word="$1"
    case "${word,,}" in
      -destination) destination="${2:-}"; shift ;;
      -value|-encoding|-itemtype|-type|-filter|-include|-exclude) [[ $# -lt 2 ]] || shift ;;
      -i*|--in-place*) in_place=1 ;;
      -e|-f|--expression|--file) script_given=1; [[ "$name" != sed || $# -lt 2 ]] || shift ;;
      of=*) files+=("${word#*=}") ;;
      -*) ;;
      *) IFS=, read -ra pieces <<< "$word"; files+=(${pieces[@]+"${pieces[@]}"}) ;;
    esac
    shift
  done
  case "$name" in
    sed)
      (( in_place )) || return 0
      (( script_given )) || files=("${files[@]:1}") ;;
    cp|copy|copy-item|cpi|ln|install)
      if [[ -n "$destination" ]]; then files=("$destination")
      elif (( ${#files[@]} )); then files=("${files[${#files[@]}-1]}"); fi ;;
  esac
  [[ -z "$destination" ]] || files+=("$destination")
  for word in ${files[@]+"${files[@]}"}; do check_path "$word"; done
}

check_delete() {
  local name="$1" word target recursive=0
  local -a targets=() pieces=()
  shift
  for word in "$@"; do
    case "${word,,}" in
      --recursive|/s) recursive=1 ;;
      /?) [[ "$name" == rm || "$name" == remove-item || "$name" == ri ]] && targets+=("$word") ;;
      -*)
        if [[ "$word" =~ ^-[fivdIrR]*[rR][fivdIrR]*$ || "${word,,}" =~ ^-re(c(u(r(se?)?)?)?)?(:.*)?$ ]]; then
          recursive=1
        fi ;;
      *) IFS=, read -ra pieces <<< "$word"; targets+=(${pieces[@]+"${pieces[@]}"}) ;;
    esac
  done
  (( recursive )) || return 0

  for target in ${targets[@]+"${targets[@]}"}; do
    target="${target//\\//}"
    while [[ "$target" == */'*' || "$target" == */'**' ]]; do target="${target%/*}/."; done
    case "$target" in '*'|'**'|'.*') target="." ;; esac
    resolve "$target" || continue
    if [[ "$REPO/" == "$REPLY/"* || "$HOME_DIR/" == "$REPLY/"* || "$REPLY" =~ ^/[a-z]$ ||
          "$REPLY/" == "$REPO/.git/"* || "$REPLY" == "$REPO/src" ]]; then
      deny "Deleting this folder would remove the repository, its history, all the source code, your home folder or a drive. Name the exact folder you want to delete."
    fi
  done
}

check_command() {
  local -a words=("$@")
  local i=0 name word previous=""

  # Step over variables and wrappers, as in: FOO=1 sudo timeout 60 git push
  while (( i < ${#words[@]} )); do
    word="${words[i]}"
    if [[ "$word" == [Bb][Ii][Oo][Tt][Rr][Aa][Cc][Kk][Rr]_SKIP_HOOKS=* ]]; then deny "$BYPASS"; fi
    if [[ "$word" =~ ^[A-Za-z_][A-Za-z0-9_]*= ]]; then i=$(( i + 1 )); continue; fi
    case "$word" in
      sudo|env|command|exec|time|nohup|then|do|else|if|while|until|'!'|xargs|timeout|wsl)
        previous="$word"; i=$(( i + 1 )); continue ;;
      -*|[0-9]*)
        if [[ -n "$previous" ]]; then i=$(( i + 1 )); continue; fi ;;
    esac
    break
  done
  (( i < ${#words[@]} )) || return 0

  name="${words[i],,}"
  words=("${words[@]:i+1}")

  if [[ "$name" == '$env:biotrackr_skip_hooks'* && ( "$name" == *=* || "${words[0]:-}" == =* ) ]]; then
    deny "$BYPASS"
  fi

  name="${name//\\//}"; name="${name##*/}"; name="${name%.exe}"; name="${name%.cmd}"
  case "$name" in
    export|declare|typeset|set|setx|set-item|si|new-item|ni|set-content)
      for word in ${words[@]+"${words[@]}"}; do
        case "${word,,}" in
          biotrackr_skip_hooks=*|env:biotrackr_skip_hooks|env:/biotrackr_skip_hooks|'env:\biotrackr_skip_hooks')
            deny "$BYPASS" ;;
          biotrackr_skip_hooks) [[ "$name" != setx ]] || deny "$BYPASS" ;;
        esac
      done
      case "$name" in new-item|ni|set-content) check_writes "$name" ${words[@]+"${words[@]}"} ;; esac ;;
    git) check_git ${words[@]+"${words[@]}"} ;;
    az|azd) check_azure "$name" ${words[@]+"${words[@]}"} ;;
    rm|remove-item|ri|del|erase|rd|rmdir)
      check_delete "$name" ${words[@]+"${words[@]}"}
      check_writes "$name" ${words[@]+"${words[@]}"} ;;
    sed|tee|tee-object|truncate|dd|cp|copy|copy-item|cpi|mv|move|move-item|mi|ln|install|\
    add-content|ac|out-file|clear-content|clc|rename-item|rni)
      check_writes "$name" ${words[@]+"${words[@]}"} ;;
    cd|chdir|pushd|set-location|sl|push-location)
      for word in ${words[@]+"${words[@]}"}; do
        [[ "$word" != -* ]] || continue
        if resolve "$word"; then CURRENT="$REPLY"; else CURRENT="/unknown/folder"; fi
        break
      done ;;
    pull-dev-secrets.sh|bash|sh|zsh|source|.)
      for word in "$name" ${words[@]+"${words[@]}"}; do
        word="${word//\\//}"
        [[ "${word##*/}" != pull-dev-secrets.sh ]] ||
          deny "Agents do not load secrets. Use made-up values in tests, or ask the owner to run it themselves."
      done ;;
  esac
}

# --- Decide --------------------------------------------------------------------

main() {
  local parsed line
  local -a fields=() folders=()
  parsed="$(LC_ALL=C awk "$PARSER")" || exit 1

  while IFS= read -r line; do
    IFS=$'\037' read -ra fields <<< "$line"
    if (( ONLY_NOTES )); then
      case "${fields[0]:-}" in
        seg|write|enter|bad) deny "$NOTES_ONLY" ;;
        agent)
          case "${fields[1]:-}" in
            ""|*:*|explore|task|general-purpose|research|rubber-duck|code-review|security-review) deny "$OWN_REVIEW" ;;
          esac ;;
      esac
    fi
    case "${fields[0]:-}" in
      cwd)  if [[ -n "${fields[1]:-}" ]]; then canonical "${fields[1]}"; CURRENT="$REPLY"; EXACT=1 canonical "${fields[1]}"; EXACT_CURRENT="$REPLY"; fi ;;
      path|write) check_path "${fields[1]:-}" ;;
      # The end marker keeps a trailing empty word, as in: git config x ""
      seg)  check_command "${fields[@]:1:${#fields[@]}-2}" ;;
      # A child shell cannot change the folder its parent is in.
      enter) folders+=("$CURRENT") ;;
      leave)
        if (( ${#folders[@]} )); then
          CURRENT="${folders[${#folders[@]}-1]}"
          unset "folders[$(( ${#folders[@]} - 1 ))]"
        fi ;;
      bad)  ask "The guardrail could not read this tool call, so it cannot tell whether it is safe." ;;
    esac
  done <<< "$parsed"

  if [[ -n "$ASK_REASON" ]]; then
    printf '{"permissionDecision":"%s","permissionDecisionReason":"%s"}\n' \
      "$ASK_DECISION" "$ASK_REASON"
  fi
}

main
