<#
.SYNOPSIS
    Checks that a Threat Dragon model is complete and safe to keep.
.DESCRIPTION
    Threat Dragon only warns about a broken file, and then shows a diagram with parts missing.
    Exit 0 means the file is sound. Exit 1 means it is not, and lists each problem.
    It does not judge whether the threats are right.
    With -Fix, it first sets hasOpenThreats and the line colours, which follow from the threats.
.EXAMPLE
    pwsh .github/skills/threat-model/scripts/check-model.ps1 docs/scratch/threat-models/chat.json
#>
param([Parameter(Mandatory)][string]$Path, [switch]$Fix)

$ErrorActionPreference = 'Stop'
$types = @{
    'actor'              = 'tm.Actor', @('Spoofing', 'Repudiation')
    'process'            = 'tm.Process', @('Spoofing', 'Tampering', 'Repudiation', 'Information disclosure', 'Denial of service', 'Elevation of privilege')
    'store'              = 'tm.Store', @('Tampering', 'Repudiation', 'Information disclosure', 'Denial of service')
    'flow'               = 'tm.Flow', @('Tampering', 'Information disclosure', 'Denial of service')
    'trust-boundary-box' = 'tm.BoundaryBox', @()
}

if (-not (Test-Path $Path)) { Write-Output "There is no file at $Path."; exit 1 }
$file = (Resolve-Path $Path).Path
try { $model = Get-Content $file -Raw | ConvertFrom-Json -Depth 50 }
catch { Write-Output "The file is not valid JSON: $($_.Exception.Message)"; exit 1 }

if ($Fix) {
    foreach ($cell in $model.detail.diagrams.cells | Where-Object shape -in 'actor', 'process', 'store', 'flow') {
        $isOpen = [bool]@($cell.data.threats | Where-Object status -EQ 'Open').Count
        $cell.data | Add-Member hasOpenThreats $isOpen -Force
        foreach ($line in $cell.attrs.body, $cell.attrs.line, $cell.attrs.topLine, $cell.attrs.bottomLine | Where-Object { $_ }) {
            $line | Add-Member stroke ($isOpen ? 'red' : '#333333') -Force
            $line | Add-Member strokeWidth ($isOpen ? 3 : 1.5) -Force
        }
    }
    [IO.File]::WriteAllText($file, ($model | ConvertTo-Json -Depth 50).Replace("`r`n", "`n") + "`n")
}

$problems = [Collections.Generic.List[string]]::new()

# The example describes nothing real, so it is the only model that may be committed.
$example = Join-Path (Split-Path $PSScriptRoot) 'assets' 'example.json'
if ($file -ne $example) {
    git -C (Split-Path $file) check-ignore --quiet $file 2>$null
    if ($LASTEXITCODE -ne 0) { $problems.Add('Git does not ignore this file, and the repository is public. Move it to docs/scratch/threat-models/.') }
}

if ("$($model.version)" -notlike '2.*') { $problems.Add("version is '$($model.version)', but it must start with 2.") }
if (-not $model.summary.title) { $problems.Add('summary.title is missing.') }
foreach ($field in 'contributors', 'diagrams', 'diagramTop', 'reviewer', 'threatTop') {
    if ($field -notin $model.detail.PSObject.Properties.Name) { $problems.Add("detail.$field is missing.") }
}
if (-not $model.detail.diagrams) { $problems.Add('There are no diagrams.') }

$ids = [Collections.Generic.HashSet[string]]::new()
$threatIds = [Collections.Generic.HashSet[string]]::new()
$numbers = [Collections.Generic.HashSet[int]]::new()
$open = 0
foreach ($diagram in $model.detail.diagrams) {
    foreach ($field in 'id', 'title', 'diagramType', 'thumbnail', 'version') {
        if ("$($diagram.$field)" -eq '') { $problems.Add("Diagram '$($diagram.title)': $field is missing.") }
    }
    if ($diagram.id -ge $model.detail.diagramTop) { $problems.Add("diagramTop must be higher than diagram id $($diagram.id).") }
    if (-not $diagram.cells) { $problems.Add("Diagram '$($diagram.title)' is empty.") }

    $parts = @($diagram.cells | Where-Object shape -in 'actor', 'process', 'store')
    foreach ($cell in $diagram.cells) {
        $name = "'$($cell.id)'"
        if (-not $cell.id -or -not $ids.Add($cell.id)) { $problems.Add("$name is missing or used twice as an id.") }
        if ("$($cell.shape)" -notin $types.Keys) { $problems.Add("$name has the shape '$($cell.shape)', which this check does not know."); continue }
        $type, $allowed = $types[$cell.shape]
        if ($cell.data.type -ne $type) { $problems.Add("$name must have data.type '$type'.") }
        if (-not $cell.data.name) { $problems.Add("$name has no data.name.") }
        if ($cell.zIndex -isnot [long]) { $problems.Add("$name needs a whole number for zIndex.") }

        if ($cell.shape -eq 'flow') {
            foreach ($end in 'source', 'target') {
                if ($cell.$end.cell -notin $parts.id) { $problems.Add("$name has a $end of '$($cell.$end.cell)', which is not a part of this diagram.") }
            }
            $label = $cell.labels[0].attrs.label.text
        }
        else {
            if ($null -eq $cell.position.x -or $null -eq $cell.position.y -or -not $cell.size.width -or -not $cell.size.height) { $problems.Add("$name needs a position and a size.") }
            $label = $cell.shape -eq 'trust-boundary-box' ? $cell.attrs.label.text : $cell.attrs.text.text
        }
        if ($label -ne $cell.data.name) { $problems.Add("$name is labelled '$label', but data.name is '$($cell.data.name)'.") }

        foreach ($threat in $cell.data.threats) {
            $which = "Threat $($threat.number) on $name"
            foreach ($field in 'id', 'title', 'description', 'mitigation') { if (-not $threat.$field) { $problems.Add("${which}: $field is missing.") } }
            if ($threat.id -and -not $threatIds.Add($threat.id)) { $problems.Add("${which}: the id '$($threat.id)' is used twice, so Threat Dragon would open the wrong threat.") }
            if ($threat.type -cnotin $allowed) { $problems.Add("${which}: '$($threat.type)' is not a type for this shape. Use: $($allowed -join ', ').") }
            if ($threat.status -cnotin 'Open', 'Mitigated', 'NotApplicable') { $problems.Add("${which}: status must be Open, Mitigated or NotApplicable.") }
            if ($threat.severity -cnotin 'Critical', 'High', 'Medium', 'Low', 'TBD') { $problems.Add("${which}: severity must be Critical, High, Medium, Low or TBD.") }
            if ($null -eq $threat.number -or -not $numbers.Add($threat.number)) { $problems.Add("${which}: the number is missing or used twice.") }
            if ($threat.number -gt $model.detail.threatTop) { $problems.Add("${which}: threatTop must be at least $($threat.number).") }
        }
        $isOpen = @($cell.data.threats | Where-Object status -EQ 'Open').Count
        $open += $isOpen
        if ($cell.data.hasOpenThreats -isnot [bool] -or $cell.data.hasOpenThreats -ne [bool]$isOpen) { $problems.Add("$name must have hasOpenThreats set to $("$([bool]$isOpen)".ToLower()).") }
    }

    for ($i = 0; $i -lt $parts.Count; $i++) {
        for ($j = $i + 1; $j -lt $parts.Count; $j++) {
            $a, $b = $parts[$i], $parts[$j]
            if ($a.position.x -lt $b.position.x + $b.size.width -and $b.position.x -lt $a.position.x + $a.size.width -and
                $a.position.y -lt $b.position.y + $b.size.height -and $b.position.y -lt $a.position.y + $a.size.height) { $problems.Add("'$($a.id)' and '$($b.id)' overlap.") }
        }
    }
}

if ($problems.Count) {
    Write-Output "MODEL CHECK FAILED: $file"
    $problems | ForEach-Object { Write-Output "  - $_" }
    exit 1
}
Write-Output "model check: OK. $($numbers.Count) threats, $open open."
exit 0
