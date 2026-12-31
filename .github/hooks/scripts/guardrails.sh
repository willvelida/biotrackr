#!/usr/bin/env bash
# Copilot guardrail: runs before Copilot uses a shell, edits a file, or uses a GitHub
# tool that can merge, start a workflow or change files. The matcher in guardrails.json
# decides which tools reach it.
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
#   refuse <what>  a GitHub tool that would merge, run a workflow or change settings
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
  if (match(substr(J, P, 64), /^[-+.0-9A-Za-z]+/)) { V[path] = substr(J, P, RLENGTH); P += RLENGTH }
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

# Finds the } or ) that closes a block, or the end of the text.
function block_end(s, i, ps, opener, closer,   n, c, open, quote, word, start) {
  n = length(s); open = 1; quote = ""; start = i
  for (; i <= n; i++) {
    c = substr(s, i, 1)
    if (quote != "\047" && c == (ps ? "`" : "\\")) i++
    else if (quote == "\"" && substr(s, i, 2) == "$(") i = block_end(s, i + 2, ps, "(", ")")
    else if (quote != "") { if (c == quote) quote = "" }
    # A quote or a bracket in a comment does not count.
    else if (c == "#" && ((i == start && opener == "(") || substr(s, i - 1, 1) ~ /[ \t\n;|&(]/)) {
      while (i < n && substr(s, i + 1, 1) != "\n") i++
    }
    else if (!ps && substr(s, i, 3) == "<<<") i += 2
    # A bracket in the text of a here-document closes nothing.
    else if (!ps && c == "<" && match(substr(s, i, 80), /^<<-?[ \t]*["\047]?[A-Za-z_][A-Za-z0-9_]*["\047]?/)) {
      word = substr(s, i, RLENGTH); gsub(/[^A-Za-z0-9_]/, "", word)
      if (match(substr(s, i), "\n[ \t]*" word "[ \t\r]*(\n|$)")) i += RSTART + RLENGTH - 2
    }
    else if (c == "\"" || c == "\047") quote = c
    else if (c == opener) open++
    else if (c == closer && --open == 0) return i
  }
  return n + 1
}

# Finds the ` that closes a command in bash, or the end of the text.
function tick_end(s, i,   n) {
  n = length(s)
  for (; i <= n && substr(s, i, 1) != "`"; i++) if (substr(s, i, 1) == "\\") i++
  return i > n ? n + 1 : i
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

function split_commands(s, ps, depth,   n, i, c, d, q, e, word, has, count, T, inner, end_word, raw, open) {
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
      i++; has = 1; inner = ""; raw = ""; open = 0; e = ps ? "`" : "\\"
      while (i <= n) {
        c = substr(s, i, 1); d = substr(s, i + 1, 1)
        if (c == "\"") { i++; break }
        if (c == e && d ~ /["$`\\]/) { inner = inner d; raw = raw d; i += 2; continue }
        # A command has its own quotes, which do not end this string.
        if (depth < 4 && !open && ((c == "$" && d == "(") || (!ps && c == "`"))) {
          q = (c == "$") ? block_end(s, i + 2, ps, "(", ")") : tick_end(s, i + 1)
          if (q <= n) {
            if (c == "`") split_child(substr(s, i + 1, q - i - 1), ps, depth + 1, ps)
            inner = inner "$()"; raw = raw substr(s, i, q - i + 1); i = q + 1
            continue
          }
          open = 1
        }
        inner = inner c; raw = raw c; i++
      }
      word = word inner
      q = index(raw, "$(")
      if (q && depth < 4) split_child(substr(raw, q + 2), ps, depth + 1, ps)
      continue
    }

    if (c == "#" && !has) {
      q = index(substr(s, i), "\n")
      if (!q) break
      i += q - 1
      continue
    }

    # gh fills these in itself, so they do not start a block.
    if (c == "{" && match(substr(s, i, 8), /^[{](owner|repo|branch)[}]/)) {
      word = word substr(s, i, RLENGTH); has = 1; i += RLENGTH
      continue
    }

    # A PowerShell hash table is one argument. Anything that runs inside it is still checked.
    if (ps && c == "@" && d == "{" && depth < 4) {
      q = block_end(s, i + 2, ps, "{", "}")
      word = word "@{}"; has = 1
      split_child(substr(s, i + 2, q - i - 2), ps, depth + 1, ps)
      i = q + 1
      continue
    }

    # A list of texts after -ArgumentList is not a command.
    if (ps && c == "@" && d == "(" && tolower(has ? word : T[count]) ~ (has ? "^-a[a-z]*:$" : "^-a[a-z]*:?$") &&
        substr(s, i + 2, 80) ~ /^[ \t\r\n]*["\047]/) { i += 2; continue }

    # The result of a command is part of the word around it, as in repos/$(cat x)/merges.
    # Without this, the rest of the outer command would be lost.
    if (depth < 4 && ((c == "$" && d == "(") || (!ps && c == "`"))) {
      e = (c == "$") ? 2 : 1
      if (e == 2) q = block_end(s, i + 2, ps, "(", ")")
      else q = tick_end(s, i + 1)
      word = word "$()"; has = 1
      split_child(substr(s, i + e, q - i - e), ps, depth + 1, ps)
      i = q + 1
      continue
    }

    # One ${...} can hold another, or a command.
    if (c == "$" && d == "{") {
      q = ps ? n + 1 : block_end(s, i + 2, ps, "{", "}")
      if (q > n) { q = index(substr(s, i), "}"); q = q ? i + q - 1 : n + 1 }
      if (q <= n) {
        inner = substr(s, i, q - i + 1); word = word inner; has = 1; i = q + 1
        q = index(inner, "$(")
        if (q && depth < 4) split_child(substr(inner, q + 2), ps, depth + 1, ps)
        continue
      }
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

  # The name of a server can come first, as in github-merge_pull_request.
  name = tool; sub("^.*[-/]", "", name)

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
  } else if (name == "merge_pull_request") {
    emit("refuse", "merge")
  } else if (name == "delete_repository") {
    emit("refuse", "settings")
  } else if (name == "actions_run_trigger") {
    if (V["/toolArgs/method"] !~ /^(cancel_workflow_run|delete_workflow_run_logs)$/) emit("refuse", "run")
  } else if (name == "run_artifact_action") {
    if (V["/toolArgs/actionId"] == "") { print "bad"; exit }
    if (tolower(V["/toolArgs/actionId"]) ~ /merge/) emit("refuse", "merge")
  } else if (name == "set_artifact_automation") {
    if (V["/toolArgs/values/merge"] !~ /^(|never|false)$/) emit("refuse", "merge")
  } else if (name == "create_or_update_file" || name == "delete_file") {
    if (V["/toolArgs/path"] == "") { print "bad"; exit }
    emit("path", V["/toolArgs/path"])
  } else if (name == "push_files") {
    for (i = 0; ("/toolArgs/files/" i "/path") in V; i++) emit("path", V["/toolArgs/files/" i "/path"])
    if (!i) print "bad"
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

enter_folder() {
  if resolve "$1"; then CURRENT="$REPLY"; else CURRENT="/unknown/folder"; fi
}

readonly ASK_WORKFLOW="This changes a workflow, which decides what is tested and what reaches Azure, so the owner has to agree first. If you cannot ask, leave the file alone and describe the change in the pull request."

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
    */.github/workflows/*) ask "$ASK_WORKFLOW" ;;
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
  # git -C changes the folder for this command only.
  local CURRENT="$CURRENT"

  for (( i = 0; i < ${#args[@]}; i++ )); do
    word="${args[i]}"; lower="${word,,}"
    case "$word" in
      -C|--work-tree) enter_folder "${args[i+1]:-}"; i=$(( i + 1 )) ;;
      --work-tree=*) enter_folder "${word#*=}" ;;
      -c)
        lower="${args[i+1]:-}"; lower="${lower,,}"
        [[ "$lower" != core.hookspath=* || "$lower" == core.hookspath=.githooks ]] || deny "$BYPASS"
        i=$(( i + 1 )) ;;
      --git-dir|--namespace) i=$(( i + 1 )) ;;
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
    credential) [[ "${args[0]:-}" != fill ]] || deny "$NO_LOGIN" ;;
    rm|mv) check_writes "git-$sub" "${args[@]}" ;;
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

# --- GitHub --------------------------------------------------------------------
# These are refused and not asked about, because a chat that approves tools
# automatically answers the question itself (seen 2026-12-31).

readonly NO_MERGE="Agents do not merge pull requests, or set them to merge. The owner does that by hand. Say that the pull request is ready, and stop there."
readonly NO_RUN="Agents do not start, restart or approve workflow runs, because a run can deploy. The owner does that by hand. Say which run is needed and why."
readonly NO_SETTINGS="Agents do not change the settings of the repository on GitHub. The owner does that by hand. Describe the change you need."
readonly NO_LOGIN="This prints the login of the owner. Use gh for GitHub and git for pushing, which sign in by themselves."
readonly NO_ALIAS="Agents do not add names for gh commands, because the guardrail would not know them. Write the command in full."
readonly NO_GUESS="The guardrail cannot see what this would change. Write the subcommand, the address and the query in the command itself, not in a variable or a file."
readonly USE_GIT="This commits files straight to GitHub, where the guardrail cannot see which ones. Commit with git and push instead."
readonly USE_GH="Agents only read from the GitHub API with this tool. To change something, use gh, which the guardrail can check."

check_github() {
  local word i
  local -a args=("$@") names=()
  for (( i = 0; i < ${#args[@]}; i++ )); do
    word="${args[i]}"
    case "$word" in
      -h|--help|--version|-*=*) ;;
      # gh takes the word after any other option as its value, until it has a subcommand.
      -?|--*) i=$(( i + 1 )) ;;
      -*) ;;
      *)
        names+=("${word,,}")
        if [[ "${names[0]}" == api ]]; then check_api "${args[@]:i+1}"; return; fi ;;
    esac
  done
  case "${names[0]:-} ${names[1]:-}" in
    [@$]*|pr\ [@$]*|run\ [@$]*|workflow\ [@$]*|repo\ [@$]*|secret\ [@$]*|variable\ [@$]*|alias\ [@$]*|auth\ [@$]*) deny "$NO_GUESS" ;;
  esac
  case "${names[0]:-} ${names[1]:-} ${names[2]:-}" in
    'pr merge '*) deny "$NO_MERGE" ;;
    'run rerun '*|'workflow run '*) deny "$NO_RUN" ;;
    'workflow enable '*|'workflow disable '*|\
    'repo edit '*|'repo delete '*|'repo archive '*|'repo unarchive '*|'repo rename '*|\
    'repo deploy-key add'|'repo deploy-key delete'|\
    'repo autolink create'|'repo autolink new'|'repo autolink delete'|\
    'secret set '*|'secret delete '*|'secret remove '*|\
    'variable set '*|'variable delete '*|'variable remove '*) deny "$NO_SETTINGS" ;;
    'alias set '*|'alias import '*) deny "$NO_ALIAS" ;;
    'auth token '*) deny "$NO_LOGIN" ;;
    'auth status '*)
      for word in "${args[@]}"; do
        case "$word" in --show-token*|-t|-[a-z]*t*) deny "$NO_LOGIN" ;; esac
      done ;;
  esac
}

# Sets REPLY to the text with $ in place of each ${...}, because a / or a ? inside it is
# not part of the address. The parser has already done this for $(...) and `...`.
hide_variables() {
  local text="$1" result="" i open
  while [[ "$text" == *'${'* ]]; do
    result+="${text%%'${'*}\$"; text="${text#*'${'}"; open=1
    for (( i = 0; i < ${#text} && open; i++ )); do
      case "${text:i:1}" in '{') open=$(( open + 1 )) ;; '}') open=$(( open - 1 )) ;; esac
    done
    text="${text:i}"
  done
  REPLY="$result$text"
}

# gh api [options] <address>
check_api() {
  local word name value method="" sends=0 hidden=0 query="" has_query=0 address="" list=0 owner repo rest sure=1
  while (( $# )); do
    word="$1"; shift
    case "$word" in
      --*=*) name="${word%%=*}"; value="${word#*=}" ;;
      --method|--field|--raw-field|--input|--header|--jq|--template|--cache|--preview|--hostname)
        name="$word"; value="${1:-}"; (( $# == 0 )) || shift ;;
      --*) continue ;;
      -?*)
        # -i takes no value, so it can stand in front of another one, as in -iX PUT.
        word="${word#-}"
        while [[ "$word" == i* ]]; do word="${word#i}"; done
        [[ -n "$word" ]] || continue
        name="-${word:0:1}"; value="${word:1}"
        if [[ -n "$value" ]]; then value="${value#=}"
        else value="${1:-}"; (( $# == 0 )) || shift; fi ;;
      # A list of arguments in a variable can hold anything, such as another method.
      @[a-zA-Z_]*|*'[@]'*|*'[*]'*|'$@'|'$*') list=1; continue ;;
      *) [[ -n "$address" ]] || address="$word"; continue ;;
    esac
    case "$name" in
      -X|--method) method="${value^^}" ;;
      -f|-F|--field|--raw-field)
        sends=1
        if [[ "$value" == query=* ]]; then has_query=1; query="${value#query=}"; fi ;;
      --input) sends=1; hidden=1 ;;
    esac
  done

  hide_variables "$address"; address="${REPLY,,}"
  address="${address#https://api.github.com}"; address="${address%%\?*}"
  while [[ "$address" == /* ]]; do address="${address#/}"; done
  address="${address%/}"
  if [[ "$address" =~ ^[$][^/]*/((repos|repositories)/.*|graphql)$ ]]; then address="${BASH_REMATCH[1]}"; fi
  (( ! list )) || [[ "$method" == GET ]] || deny "$NO_GUESS"
  if [[ "$address" == graphql ]]; then check_graphql "$query" "$has_query" "$(( hidden || (sends && ! has_query) ))"; return; fi

  [[ -n "$method" ]] || { if (( sends )); then method=POST; else method=GET; fi; }
  [[ "$method" != GET && "$method" != HEAD ]] || return 0
  # A write is refused when it is not clear what it writes to.
  word="${address//\{owner\}/}"; word="${word//\{repo\}/}"; word="${word//\{branch\}/}"
  [[ -n "$address" && "$word" != *[\"\'{}[:space:]]* && ! "$address" =~ ^(repos/)?[$][^/]*$ ]] || deny "$NO_GUESS"

  if [[ "$address" =~ ^repositories/[^/]+(/.*)?$ ]]; then check_address "$method" "${BASH_REMATCH[1]}" 1; fi
  # One variable can hold the owner and the name, or everything before the rest. So
  # repos/$x/issues/$n is read both ways, and only the likely one has to be clear.
  if [[ "$address" =~ ^repos/([^/]+)/([^/]+)(/.*)?$ ]]; then
    owner="${BASH_REMATCH[1]}"; repo="${BASH_REMATCH[2]}"; rest="${BASH_REMATCH[3]}"
    if [[ "$owner" == *'$'* && "$repo" != *'$'* ]]; then sure=0; fi
    if [[ "$owner" == *'$'* && "$repo" == *'$'* && -z "$rest" ]]; then deny "$NO_GUESS"; fi
    check_address "$method" "$rest" "$sure"
  fi
  if [[ "$address" =~ ^(repos/)?[$][^/]*(/.+)$ ]]; then
    rest="${BASH_REMATCH[2]}"; sure=1
    if [[ -n "${BASH_REMATCH[1]}" && "$rest" =~ ^/[^/]*[$] ]]; then sure=0; fi
    check_address "$method" "$rest" "$sure"
  fi
}

# check_address <method> <the address after the repository> <1 if it has to be clear>
check_address() {
  local id='[^/]+' rest="$2" sure="$3" unclear='[^/]*[$][^/]*'
  # A POST to the repository itself does not exist. It is seen here when a variable
  # holds the owner and the name, as in repos/$REPO/issues.
  if [[ -z "$rest" ]]; then [[ "$1" == POST ]] || deny "$NO_SETTINGS"; return 0; fi

  [[ ! "$rest" =~ ^/(pulls/$id/merge(-async)?|merges)$ ]] || deny "$NO_MERGE"
  [[ ! "$rest" =~ ^/(dispatches|dependabot/updates(/.*)?|actions/workflows/$id/dispatches|actions/jobs/$id/rerun|check-(runs|suites)/$id/rerequest|actions/runs/$id/(rerun|rerun-failed-jobs|approve|pending_deployments|deployment_protection_rule))$ ]] ||
    deny "$NO_RUN"
  [[ ! "$rest" =~ ^/(actions/workflows/$id/(enable|disable)|branches/$id/rename|code-scanning/(default-setup|ai-scan)|code-quality/setup|copilot/code-review/settings|dependabot/runner-settings|actions/cache/(retention|storage)-limit)$ ]] ||
    deny "$NO_SETTINGS"
  [[ ! "$rest" =~ ^/(branches/$id/protection|rulesets|environments|hooks|keys|collaborators|invitations|autolinks|topics|transfer|pages|properties|interaction-limits|vulnerability-alerts|automated-security-fixes|private-vulnerability-reporting|immutable-releases|actions/(permissions|policies|secrets|variables|oidc|runners)|(dependabot|codespaces|agents)/secrets|agents/variables)(/.*)?$ ]] ||
    deny "$NO_SETTINGS"
  [[ ! "$rest" =~ ^/git/trees$ ]] || deny "$USE_GIT"
  # A variable can stand for a number or a name, but not for the part that says what is changed.
  if (( sure )); then
    [[ ! "$rest" =~ ^/($unclear(/.*)?|(pulls/([0-9]+|$unclear)|branches/$id|actions/(runs|workflows|jobs)/$id|check-(runs|suites)/$id)/$unclear|(git|actions|actions/cache|code-scanning|code-quality|copilot|copilot/code-review|dependabot|codespaces|agents)/$unclear(/.*)?)$ ]] ||
      deny "$NO_GUESS"
  fi
  if [[ "$rest" == /contents/* ]]; then
    [[ "$rest" != *'$'* ]] || deny "$NO_GUESS"
    rest="${rest#/contents/}"; check_path "${rest//%2f//}"
  fi
}

# GraphQL has one address for everything, so only the query says what it does.
check_graphql() {
  local query="${1,,}" has_query="$2" hidden="$3"
  (( ! hidden )) || deny "$NO_GUESS"
  (( has_query )) || return 0
  [[ "$query" != *'$('* && "$query" != *'`'* ]] || deny "$NO_GUESS"
  # A variable can hold a value, but not the kind of query, all of it, or the name of a mutation.
  hide_variables "$query"; query="$REPLY"
  [[ "$query" == *'{'* && ! "$query" =~ ^[[:space:]]*[@$] ]] || deny "$NO_GUESS"
  [[ "$query" == *mutation* ]] || return 0
  [[ ! "$query" =~ [{][[:space:]]*[$] ]] || deny "$NO_GUESS"
  [[ ! "$query" =~ mergepullrequest|mergebranch|pullrequestautomerge|pullrequestagentmerge|enqueuepullrequest ]] || deny "$NO_MERGE"
  [[ "$query" != *createcommitonbranch* ]] || deny "$USE_GIT"
  [[ ! "$query" =~ approvedeployments|rerequestchecksuite ]] || deny "$NO_RUN"
  [[ ! "$query" =~ repositoryruleset|branchprotectionrule|(create|update|delete|pin|reorder)environment|updaterepository|archiverepository|updatetopics|setrepositoryinteractionlimit|repositorycustomproperty ]] ||
    deny "$NO_SETTINGS"
}

# curl, wget and the PowerShell web commands: what they send, and where they save it
check_web() {
  local tool="$1" word name value method="" body=0 as_query=0 github=0
  shift
  for word in "$@"; do [[ "${word,,}" != *api.github.com* ]] || github=1; done

  while (( $# )); do
    word="$1"; shift
    [[ "$word" == -?* ]] || continue
    if [[ "$tool" == powershell ]]; then
      # PowerShell takes any short form that is clear, and -Name:value.
      word="${word,,}"; name="${word%%:*}"; value="${1:-}"
      [[ "$word" != *:* ]] || value="${word#*:}"
      case "$name" in
        -me*|-cu*|-cm) method="$value" ;;
        -b*|-infi*|-for*) body=1 ;;
        -ou*) check_path "$value" ;;
      esac
      continue
    fi
    case "$word" in
      --request=*|--method=*) method="${word#*=}" ;;
      --request|--method) method="${1:-}" ;;
      --output=*|--output-dir=*|--output-document=*|--directory-prefix=*) check_path "${word#*=}" ;;
      --output|--output-dir|--output-document|--directory-prefix) check_path "${1:-}" ;;
      --get) as_query=1 ;;
      --data*|--json*|--form*|--upload-file*|--post-data*|--post-file*|--body-data*|--body-file*) body=1 ;;
      --*) ;;
      *)
        if [[ "$tool" == wget ]]; then
          if [[ "$word" =~ ^-[a-zA-Z]*[OP](.*)$ ]]; then check_path "${BASH_REMATCH[1]:-${1:-}}"; fi
          continue
        fi
        word="${word#-}"
        while [[ -n "$word" ]]; do
          name="${word:0:1}"; word="${word:1}"
          case "$name" in
            X) method="${word:-${1:-}}"; method="${method#=}"; break ;;
            d|F|T) body=1; break ;;
            G) as_query=1 ;;
            o) check_path "${word:-${1:-}}"; break ;;
            # These take a value, so the letters after them are not options.
            [AbcCDeEhHKmPQrtuUwxyYz]) break ;;
          esac
        done ;;
    esac
  done
  (( github )) || return 0
  case "${method^^}" in ''|GET|HEAD) ;; *) deny "$USE_GH" ;; esac
  (( ! body || as_query )) || deny "$USE_GH"
}

# sed and perl only change a file with -i. Their short options can be joined, and a
# value can be attached, as in perl -pi -e's/a/b/'.
check_in_place() {
  local name="$1" word letter in_place=0 script_given=0
  local -a files=()
  shift
  while (( $# )); do
    word="$1"; shift
    case "$word" in
      --expression=*|--file=*) script_given=1 ;;
      --expression|--file) script_given=1; (( $# == 0 )) || shift ;;
      --in-place*) in_place=1 ;;
      --*) ;;
      -?*)
        word="${word#-}"
        while [[ -n "$word" ]]; do
          letter="${word:0:1}"; word="${word:1}"
          case "$name$letter" in
            sedi|perli) in_place=1; break ;;
            sede|sedf|perle|perlE) script_given=1; [[ -n "$word" || $# -eq 0 ]] || shift; break ;;
            sedl|perlI) [[ -n "$word" || $# -eq 0 ]] || shift; break ;;
            perl[CDFMmx]) break ;;
          esac
        done ;;
      *) files+=("$word") ;;
    esac
  done
  (( in_place )) || return 0
  (( script_given )) || files=("${files[@]:1}")
  for word in ${files[@]+"${files[@]}"}; do check_path "$word"; done
}

# Checks the files a command would change. Copying only changes the last one.
check_writes() {
  local name="$1" word destination=""
  local -a files=() pieces=()
  shift
  while (( $# )); do
    word="$1"
    if [[ "$name" =~ ^(mv|cp|ln|install)$ ]]; then
      case "$word" in
        --target-directory=*) destination="${word#*=}"; shift; continue ;;
        --target-directory) destination="${2:-}"; shift 2 || shift; continue ;;
      esac
      if [[ "$word" =~ ^-[a-zA-Z]*t$ ]]; then destination="${2:-}"; shift 2 || shift; continue; fi
      if [[ "$word" == -t?* ]]; then destination="${word#-t}"; shift; continue; fi
    fi
    case "${word,,}" in
      -destination) destination="${2:-}"; shift ;;
      -value|-encoding|-itemtype|-type|-filter|-include|-exclude) [[ $# -lt 2 ]] || shift ;;
      of=*) files+=("${word#*=}") ;;
      -*) ;;
      *) IFS=, read -ra pieces <<< "$word"; files+=(${pieces[@]+"${pieces[@]}"}) ;;
    esac
    shift
  done
  case "$name" in
    cp|copy|copy-item|cpi|ln|install)
      if [[ -n "$destination" ]]; then files=("$destination")
      elif (( ${#files[@]} )); then files=("${files[${#files[@]}-1]}"); fi ;;
  esac
  [[ -z "$destination" ]] || files+=("$destination")
  for word in ${files[@]+"${files[@]}"}; do check_path "$word"; done

  # Deleting or moving .github takes the workflows with it. The last name in a move
  # is where the files go.
  case "$name" in
    mv|git-mv|move|move-item|mi|rename-item|rni)
      if (( ${#files[@]} > 1 )); then files=("${files[@]:0:${#files[@]}-1}"); fi ;;
    rm|git-rm|remove-item|ri|del|erase|rd|rmdir) ;;
    *) return 0 ;;
  esac
  for word in ${files[@]+"${files[@]}"}; do
    word="${word//\\//}"
    while [[ "$word" == */'*' || "$word" == */'**' ]]; do word="${word%/*}"; done
    canonical "$word" "$CURRENT"
    [[ "$REPLY" != */.github ]] || ask "$ASK_WORKFLOW"
  done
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

# Splits one text into WORDS the way Windows does for a program: at spaces, except in "...".
split_text() {
  local text="$1" word="" char quoted=0 has=0 i
  WORDS=()
  for (( i = 0; i < ${#text}; i++ )); do
    char="${text:i:1}"
    if [[ "$char" == \\ && "${text:i+1:1}" == \" ]]; then word+='"'; has=1; i=$(( i + 1 ))
    elif [[ "$char" == \" ]]; then quoted=$(( ! quoted )); has=1
    elif [[ "$char" == [[:space:]] ]] && (( ! quoted )); then
      if (( has )); then WORDS+=("$word"); fi
      word=""; has=0
    else word+="$char"; has=1; fi
  done
  if (( has )); then WORDS+=("$word"); fi
}

# Start-Process <program> [-ArgumentList <text>[, <text>...]]
# PowerShell takes any short form that is clear, and -Name:value.
check_start() {
  local word program="" text="" more=0 attached
  local -a WORDS=()
  while (( $# )); do
    word="$1"; shift
    if (( ! more )); then
      attached=0
      if [[ "$word" =~ ^(-[a-zA-Z]+):(.*)$ ]]; then
        word="${BASH_REMATCH[1]}"
        if [[ -n "${BASH_REMATCH[2]}" ]]; then set -- "${BASH_REMATCH[2]}" "$@"; attached=1; fi
      fi
      case "${word,,}" in
        -f*) program="${1:-}"; (( $# == 0 )) || shift; continue ;;
        -a*) more=1; continue ;;
        -wo*|-wi*|-r*|-verb|-c*|-e*|-o*) (( $# == 0 )) || shift; continue ;;
        -*) (( ! attached )) || shift; continue ;;
      esac
      if [[ -z "$program" ]]; then program="$word"; continue; fi
    fi
    # The next word is part of the same list when there is a comma between them.
    more=0; if [[ "$word" == *, || "${1:-}" == ,* ]]; then more=1; fi
    text+=" ${word//,/ }"
  done
  [[ -n "$program" ]] || return 0
  split_text "$text"
  # Another shell splits its own text again.
  case "${program,,}" in *pwsh*|*powershell*|*cmd*|*bash*|wsl*) split_text "${WORDS[*]}" ;; esac
  check_command "$program" ${WORDS[@]+"${WORDS[@]}"}
}
check_command() {
  local -a words=("$@")
  local i=0 name word previous=""

  # Step over variables and wrappers, as in: FOO=1 sudo timeout 60 git push
  while (( i < ${#words[@]} )); do
    word="${words[i]}"
    if [[ "$word" == [Bb][Ii][Oo][Tt][Rr][Aa][Cc][Kk][Rr]_SKIP_HOOKS=* ]]; then deny "$BYPASS"; fi
    if [[ "$word" =~ ^[A-Za-z_][A-Za-z0-9_]*= ]]; then i=$(( i + 1 )); continue; fi
    # These options of xargs take a value.
    if [[ "$previous" == xargs && "$word" =~ ^(-[0oprtx]*[adEILnPs]|--(arg|del|max-[apc]|proc)[a-z-]*)$ ]]; then i=$(( i + 2 )); continue; fi
    # In ($a, $b) = command, the parser has already cut off what is in the brackets.
    case "${word,,}" in
      sudo|env|command|exec|time|nohup|then|do|else|if|while|until|'!'|xargs|timeout|wsl|return|=)
        previous="${word,,}"; i=$(( i + 1 )); continue ;;
      -*|[0-9]*)
        if [[ -n "$previous" ]]; then i=$(( i + 1 )); continue; fi ;;
    esac
    break
  done
  (( i < ${#words[@]} )) || return 0

  name="${words[i],,}"
  local -a all=("${words[@]:i}")
  words=("${words[@]:i+1}")

  if [[ "$name" == '$env:biotrackr_skip_hooks'* && ( "$name" == *=* || "${words[0]:-}" == =* ) ]]; then
    deny "$BYPASS"
  fi

  # PowerShell saves the result of a command with $x = command
  # and can put a type in front, such as [string] or [string[]].
  local type='\[[^]=]+\]+'
  local -a rest=("${all[@]}")
  if [[ "${rest[0]}" =~ ^$type$ && "${rest[1]:-}" == '$'* ]]; then rest=("${rest[@]:1}"); fi
  # In $a, $b = command, only the last name matters.
  while [[ "${rest[0]}" == *'$'* && ${#rest[@]} -gt 1 && ( "${rest[0]}" == *, || "${rest[1]}" == ,* ) ]]; do
    rest=("${rest[@]:1}"); rest[0]="${rest[0]#,}"
    if [[ -z "${rest[0]}" && ${#rest[@]} -gt 1 ]]; then rest=("${rest[@]:1}"); fi
  done
  if [[ "${rest[0]}" =~ ^($type)*[$][^=+[:space:]]+$ && "${rest[1]:-}" =~ ^\+?=(.*)$ ]]; then
    word="${BASH_REMATCH[1]}"; rest=("${rest[@]:2}")
    if [[ -n "$word" ]]; then rest=("$word" ${rest[@]+"${rest[@]}"}); fi
    check_command ${rest[@]+"${rest[@]}"}; return
  elif [[ "${rest[0]}" =~ ^($type)*[$][^=+[:space:]]+\+?=(.*)$ ]]; then
    word="${BASH_REMATCH[2]}"; rest=("${rest[@]:1}")
    if [[ -n "$word" ]]; then rest=("$word" ${rest[@]+"${rest[@]}"}); fi
    check_command ${rest[@]+"${rest[@]}"}; return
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
    gh|'$gh'|'${gh}') check_github ${words[@]+"${words[@]}"} ;;
    curl|wget) check_web "$name" ${words[@]+"${words[@]}"} ;;
    start-process|saps|start) check_start ${words[@]+"${words[@]}"} ;;
    invoke-restmethod|irm|invoke-webrequest|iwr) check_web powershell ${words[@]+"${words[@]}"} ;;
    rm|remove-item|ri|del|erase|rd|rmdir)
      check_delete "$name" ${words[@]+"${words[@]}"}
      check_writes "$name" ${words[@]+"${words[@]}"} ;;
    sed|perl) check_in_place "$name" ${words[@]+"${words[@]}"} ;;
    tee|tee-object|truncate|dd|cp|copy|copy-item|cpi|mv|move|move-item|mi|ln|install|\
    add-content|ac|out-file|clear-content|clc|rename-item|rni)
      check_writes "$name" ${words[@]+"${words[@]}"} ;;
    cd|chdir|pushd|set-location|sl|push-location)
      for word in ${words[@]+"${words[@]}"}; do
        [[ "$word" != -* ]] || continue
        enter_folder "$word"
        break
      done ;;
    pull-dev-secrets.sh|bash|sh|zsh|source|.)
      for word in "$name" ${words[@]+"${words[@]}"}; do
        word="${word//\\//}"
        [[ "${word##*/}" != pull-dev-secrets.sh ]] ||
          deny "Agents do not load secrets. Use made-up values in tests, or ask the owner to run it themselves."
      done ;;
    echo|printf|write-*|grep|rg|select-string|sls) ;;
    # Another command can start gh, as in: nice -n 5 gh pr view 1
    *)
      for (( i = 0; i < ${#words[@]}; i++ )); do
        word="${words[i],,}"; word="${word//\\//}"; word="${word##*/}"
        if [[ "$word" == gh || "$word" == gh.exe ]]; then check_github "${words[@]:i+1}"; break; fi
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
      refuse)
        case "${fields[1]:-}" in
          merge) deny "$NO_MERGE" ;;
          run)   deny "$NO_RUN" ;;
          *)     deny "$NO_SETTINGS" ;;
        esac ;;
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
