<#
.SYNOPSIS
    Checks a threat model right after an agent saves it, and tells the agent the result.
.DESCRIPTION
    A postToolUse hook for the security-engineer agent, which has no shell to run the check itself.
    Reads the finished tool call as JSON on stdin. If it saved a model in docs/scratch/threat-models/,
    runs check-model.ps1 -Fix on it, and prints the result as additionalContext. Otherwise prints nothing.

    Only the file name is taken from the tool call, so it can never check or change a file elsewhere.

    Test: bash .github/hooks/scripts/guardrails.test.sh
#>

$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '../../..')).Path
$folder = Join-Path $repo 'docs/scratch/threat-models'
$checker = Join-Path $repo '.github/skills/threat-model/scripts/check-model.ps1'

[Console]::InputEncoding = [Text.UTF8Encoding]::new($false)
$call = [Console]::In.ReadToEnd() | ConvertFrom-Json -Depth 100

# The arguments are an object, a string holding JSON, or the plain text of a patch.
$arguments = $call.toolArgs
if ($arguments -is [string]) { try { $arguments = $arguments | ConvertFrom-Json -Depth 100 } catch { Write-Verbose 'This is a patch, not JSON.' } }
$patch = if ($arguments -is [string]) { $arguments } else { "$($arguments.input)`n$($arguments.patch)" }
$paths = @($arguments.path) + @([regex]::Matches($patch, '(?m)^\*\*\* (?:Add File|Update File|Move to): (.+?)\r?$') | ForEach-Object { $_.Groups[1].Value })

$names = $paths | ForEach-Object { [regex]::Match("$_", '(?:^|[\\/])docs[\\/]scratch[\\/]threat-models[\\/]([\w-][\w.-]*\.json)\s*$').Groups[1].Value } |
    Where-Object { $_ -and (Test-Path (Join-Path $folder $_) -PathType Leaf) } | Select-Object -Unique
if (-not $names) { exit 0 }

$results = foreach ($name in $names) {
    $said = & $checker (Join-Path $folder $name) -Fix | Out-String
    if ($LASTEXITCODE -eq 0) { "$name was checked for you. $($said.Trim())" }
    else { "$name was checked for you and is NOT finished. Fix every problem below and save it again. Do not give it to the user before the check says OK.`n$($said.Trim())" }
}
$note = 'If the file is valid JSON, the check also set hasOpenThreats and the line colours, and laid the file out again. Read it before you edit it.'
@{ additionalContext = "$($results -join "`n`n")`n`n$note" } | ConvertTo-Json -Compress
exit 0
