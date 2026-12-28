<#
.SYNOPSIS
    Files the risks that the owner chose to raise as an advisory, as private drafts on GitHub.
.DESCRIPTION
    Without -Create it only checks the plan and shows what would be filed.
    It files only open risks with "Raise as: advisory". It never creates an issue, and never
    publishes, closes or changes an advisory.
    Exit 0 means it worked. Exit 1 means nothing more was filed, and says why.
.EXAMPLE
    pwsh .github/skills/security-plan/scripts/file-advisories.ps1 docs/scratch/security-plans/2026-12-27-chat.md
#>
param([Parameter(Mandatory)][string]$Path, [switch]$Create)

$ErrorActionPreference = 'Stop'
$repo = 'willvelida/biotrackr'

function Exit-NotFiled([string[]]$Problems) {
    Write-Output 'NOT FILED:'
    $Problems | ForEach-Object { Write-Output "  - $_" }
    exit 1
}

if (-not (Test-Path $Path -PathType Leaf)) { Exit-NotFiled "There is no file at $Path." }
$file = (Resolve-Path $Path).Path
git -C (Split-Path $file) check-ignore --quiet $file 2>$null
if ($LASTEXITCODE -ne 0) { Exit-NotFiled 'Git does not ignore this file, and the repository is public. Move it to docs/scratch/security-plans/.' }

$text = (Get-Content $file -Raw).Replace("`r`n", "`n")
$problems = [Collections.Generic.List[string]]::new()
$risks = foreach ($match in [regex]::Matches($text, '(?ms)^### (R\d+): ([^\n]+)\n(.*?)(?=^### R\d+:|^## |\z)')) {
    $id, $body = $match.Groups[1].Value, $match.Groups[3].Value
    $field = { param($name) [regex]::Match($body, "(?m)^\* \*\*${name}:\*\*[ ]*(.*)$").Groups[1].Value.Trim() }
    $part = { param($name) [regex]::Match($body, "(?ms)^#### $name\n(.*?)(?=^#### |\z)").Groups[1].Value.Trim() }
    $risk = [pscustomobject]@{
        Id = $id; Title = $match.Groups[2].Value.Trim(); Kind = & $field 'Kind'; Status = & $field 'Status'
        Severity = & $field 'Severity'; Affects = & $field 'Affects'; Weakness = & $field 'Weakness'; RaiseAs = & $field 'Raise as'; FiledAs = & $field 'Filed as'
        Harm = & $part 'What could happen'; Proof = & $part 'Proof'; Fix = & $part 'Fix'
    }
    if ($risk.Kind -cnotin 'Vulnerability', 'Risk') { $problems.Add("${id}: Kind must be Vulnerability or Risk.") }
    if ($risk.Status -cnotin 'Open', 'Mitigated', 'Accepted') { $problems.Add("${id}: Status must be Open, Mitigated or Accepted.") }
    if ($risk.Severity -cnotin 'Critical', 'High', 'Medium', 'Low') { $problems.Add("${id}: Severity must be Critical, High, Medium or Low.") }
    if ($risk.Weakness -cnotmatch '^(none|CWE-\d+)$') { $problems.Add("${id}: Weakness must be one CWE id, such as CWE-306, or none.") }
    if ($risk.RaiseAs -cnotin 'undecided', 'advisory', 'issue', 'nothing') { $problems.Add("${id}: Raise as must be undecided, advisory, issue or nothing.") }
    if ($risk.FiledAs -cnotmatch '^(none|GHSA(-[a-z0-9]{4}){3}\b.*|#\d+\b.*)$') { $problems.Add("${id}: Filed as must be none, an advisory id such as GHSA-..., or an issue number such as #12.") }
    foreach ($name in 'Title', 'Affects', 'Harm', 'Proof', 'Fix') {
        if (-not $risk.$name -or $risk.$name -match '^<[^>]+>$') { $problems.Add("${id}: $name is not filled in.") }
    }
    $risk
}
if (-not $risks) { $problems.Add('There are no risks. Each one needs a heading such as "### R1: Title".') }
foreach ($group in $risks | Group-Object Id | Where-Object Count -GT 1) { $problems.Add("$($group.Name) is used $($group.Count) times.") }
if ($problems.Count) { Exit-NotFiled $problems }

$listed = gh api --paginate --slurp "repos/$repo/security-advisories?per_page=100"
if ($LASTEXITCODE -ne 0) { Exit-NotFiled 'Could not read the advisories on GitHub. Check "gh auth status". You need to be an administrator of the repository.' }
$existing = @($listed | ConvertFrom-Json -Depth 50 | ForEach-Object { $_ })
Write-Output "Already on GitHub: $($existing.Count)"
$existing | ForEach-Object { Write-Output "  $($_.ghsa_id)  $($_.state)  $($_.severity)  $($_.summary)" }

$new = @()
Write-Output "`nIn the plan:"
foreach ($risk in $risks) {
    $same = $existing | Where-Object summary -EQ $risk.Title | Select-Object -First 1
    $note = if ($risk.FiledAs -ne 'none') { "skipped, already $($risk.FiledAs)" }
    elseif ($risk.Status -ne 'Open') { "skipped, $($risk.Status.ToLower())" }
    elseif ($risk.RaiseAs -eq 'undecided') { 'waiting, ask the owner: advisory, issue or nothing' }
    elseif ($risk.RaiseAs -eq 'issue') { 'not for this script, use the user-story-issue skill' }
    elseif ($risk.RaiseAs -eq 'nothing') { 'skipped, the owner chose not to raise it' }
    elseif ($same) { "skipped, same title as $($same.ghsa_id)" }
    else { $new += $risk; 'to file' }
    Write-Output "  $($risk.Id)  $($risk.Severity)  $($risk.Title)  [$note]"
}

if (-not $Create) {
    Write-Output "`nPreview only. $($new.Count) would be filed as private drafts. An advisory can be closed but not deleted. Add -Create to file them."
    exit 0
}

foreach ($risk in $new) {
    $request = @{
        summary         = $risk.Title
        description     = "**Kind:** $($risk.Kind)`n`n## What could happen`n`n$($risk.Harm)`n`n## Proof`n`n$($risk.Proof)`n`n## Fix`n`n$($risk.Fix)`n`n---`nFiled from a private security plan written with AI help. Check it before you rely on it."
        severity        = $risk.Severity.ToLower()
        cwe_ids         = @(if ($risk.Weakness -ne 'none') { $risk.Weakness })
        vulnerabilities = @(@{ package = @{ ecosystem = 'other'; name = $risk.Affects }; vulnerable_version_range = $null; patched_versions = $null; vulnerable_functions = @() })
    }
    $reply = $request | ConvertTo-Json -Depth 6 | gh api --method POST "repos/$repo/security-advisories" --input -
    if ($LASTEXITCODE -ne 0) { Exit-NotFiled "$($risk.Id): GitHub refused it. $(($reply | Out-String).Trim()) Anything listed as filed above is already in the plan, so it is safe to run this again." }
    $made = $reply | ConvertFrom-Json -Depth 50

    # Saved after each one, so a failure later cannot lead to filing it twice.
    $pattern = "(?ms)(^### $($risk.Id): .*?^\* \*\*Filed as:\*\*)[ ]*none"
    $text = [regex]::new($pattern).Replace($text, { param($found) "$($found.Groups[1].Value) $($made.ghsa_id) ($($made.html_url))" }, 1)
    [IO.File]::WriteAllText($file, $text)
    Write-Output "Filed $($risk.Id) as $($made.ghsa_id), state '$($made.state)': $($made.html_url)"
    if ($made.state -ne 'draft') { Exit-NotFiled "$($risk.Id): expected a private draft, but GitHub says '$($made.state)'. Check it now." }
}
Write-Output "Done. $($new.Count) filed."
exit 0
