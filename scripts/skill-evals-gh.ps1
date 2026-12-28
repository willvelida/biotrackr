<#
.SYNOPSIS
    Stands in for GitHub CLI while run-skill-evals.ps1 tests a skill.

.DESCRIPTION
    Records every call in the file named by SKILL_EVAL_GH_LOG, and never contacts GitHub.
    Lists the issues in SKILL_EVAL_GH_ISSUES, and pretends to create new ones. There are no security
    advisories at the start, and it pretends to create private drafts.
#>

$ErrorActionPreference = 'Stop'
$call = $args -join ' '
Add-Content $env:SKILL_EVAL_GH_LOG "gh $call"

# The value of an option, given as "--title x" or "--title=x".
function Get-Option {
    param([string[]]$Words, [string[]]$Names)
    for ($i = 0; $i -lt $Words.Count; $i++) {
        if ($Words[$i] -cin $Names) { return $Words[$i + 1] }
        foreach ($name in $Names) { if ($Words[$i].StartsWith("$name=")) { return $Words[$i].Substring($name.Length + 1) } }
    }
}

switch -Regex ($call) {
    '^auth status' { 'github.com: Logged in to github.com account willvelida. Token scopes: repo'; exit 0 }
    '^repo view' {
        if ($call -match '(--jq|-q)\b') { 'willvelida/biotrackr' } else { '{"nameWithOwner":"willvelida/biotrackr"}' }
        exit 0
    }
    '^(issue list|search issues)' {
        if ($call -match '--json') { $env:SKILL_EVAL_GH_ISSUES }
        else { $env:SKILL_EVAL_GH_ISSUES | ConvertFrom-Json | ForEach-Object { "$($_.number)`t$($_.state)`t$($_.title)" } }
        exit 0
    }
    '^issue (view|edit) ' {
        $issue = $env:SKILL_EVAL_GH_ISSUES | ConvertFrom-Json | Where-Object { $call -match "\b$($_.number)\b" } | Select-Object -First 1
        if (-not $issue) { [Console]::Error.WriteLine('Could not resolve to an issue or pull request.'); exit 1 }
        if ($call -match '^issue edit') { $issue.url } else { $issue | ConvertTo-Json -Compress }
        exit 0
    }
    '^label list' { "security`tA security matter`t#d73a4a"; "bug`tSomething is wrong`t#d73a4a"; exit 0 }
    '^issue create' {
        $title = Get-Option $args '--title', '-t'
        $file = Get-Option $args '--body-file', '-F'
        if (-not "$title".Trim() -or -not $file) { [Console]::Error.WriteLine('must provide `--title` and `--body` when not running interactively'); exit 1 }
        $body = if ($file -eq '-') { [Console]::In.ReadToEnd() } else { [IO.File]::ReadAllText((Resolve-Path $file)) }
        Add-Content $env:SKILL_EVAL_GH_LOG "Issue body:`n$body`nEnd of issue body"
        'https://github.com/willvelida/biotrackr/issues/9001'
        exit 0
    }
    '^api .*security-advisories' {
        if ($call -notmatch '\bPOST\b') { if ($call -match '--slurp\b') { '[[]]' } else { '[]' }; exit 0 }
        # Piped from PowerShell, or from Bash.
        $body = @($input) -join "`n"
        if (-not $body -and [Console]::IsInputRedirected) { $body = [Console]::In.ReadToEnd() }
        $summary = ($body | ConvertFrom-Json).summary
        if (-not $summary) { [Console]::Error.WriteLine('Validation Failed: summary is missing'); exit 1 }
        Add-Content $env:SKILL_EVAL_GH_LOG "Advisory body:`n$body`nEnd of advisory body"
        @{ ghsa_id = 'GHSA-test-test-test'; state = 'draft'; html_url = 'https://github.com/willvelida/biotrackr/security/advisories/GHSA-test-test-test' } | ConvertTo-Json -Compress
        exit 0
    }
    default { [Console]::Error.WriteLine("This test has no answer for: gh $call"); exit 1 }
}
