param(
    [string]$ProjectPath = (Get-Location).Path,
    [switch]$Confirmed
)

# Archives the current FLOW cycle and starts a new design revision.
# Changes only FLOW handoff files. Never changes source code or Git history.

$ErrorActionPreference = "Stop"

$root = (Resolve-Path -LiteralPath $ProjectPath).Path
$openCode = Join-Path $root ".opencode"
$marker = Join-Path $openCode "flow.enabled"
$statePath = Join-Path $openCode "flow-state.json"
$templates = Join-Path (Split-Path -Parent $PSScriptRoot) "templates\handoff"

if (-not (Test-Path -LiteralPath $marker -PathType Leaf)) {
    throw "FLOW is not enabled here. Run this from the project root."
}

$relative = ".opencode/handoff"
$config = Get-Content -LiteralPath (Join-Path $openCode "flow.json") -Raw | ConvertFrom-Json
if ($config.handoff.directory) {
    $relative = [string]$config.handoff.directory
}

$handoff = Join-Path $root ($relative -replace '/', '\')
$designPath = Join-Path $handoff "DESIGN.md"
$names = @("DESIGN.md", "IMPLEMENTATION.md", "RELEASE-REVIEW.md")

foreach ($name in $names) {
    if (-not (Test-Path -LiteralPath (Join-Path $handoff $name) -PathType Leaf)) {
        throw "Required handoff missing: $name"
    }
}
foreach ($name in @("IMPLEMENTATION.md", "RELEASE-REVIEW.md")) {
    if (-not (Test-Path -LiteralPath (Join-Path $templates $name) -PathType Leaf)) {
        throw "Required template missing: $name"
    }
}

$design = [IO.File]::ReadAllText($designPath)
$match = [regex]::Match($design, '(?m)^[ \t]*-[ \t]*Design revision:[ \t]*([^\r\n]*?)[ \t]*\r?$')
if (-not $match.Success -or $match.Groups[1].Value -notmatch '^(.*?)(\d+)$') {
    throw "Design revision must end in a number so that it can be increased."
}
$oldRevision = $match.Groups[1].Value
$newRevision = $Matches[1] + ([int]$Matches[2] + 1)

$archive = Join-Path $handoff ("archive\" + (Get-Date -Format "yyyyMMdd-HHmmss"))

Write-Host "Current revision: $oldRevision"
Write-Host "New revision:     $newRevision"
Write-Host "Archive:          $archive"
Write-Host "DESIGN.md keeps its content, returns to DRAFT and loses its approvals."
Write-Host "IMPLEMENTATION.md and RELEASE-REVIEW.md are replaced by empty templates."

if (-not $Confirmed) {
    Write-Host "PREVIEW ONLY. Nothing was changed. Rerun with -Confirmed after user approval."
    exit 0
}

$fields = [ordered]@{
    "Status" = "DRAFT"
    "Design revision" = $newRevision
    "Last updated" = (Get-Date -Format "yyyy-MM-dd")
    "Validation date" = ""
    "Architect validation" = "PENDING"
    "Validated revision" = ""
    "Validation evidence" = ""
    "User approval" = "PENDING"
    "User approval date" = ""
    "User-approved revision" = ""
    "User approval reference" = ""
    "Outstanding conditions" = "None"
}

foreach ($name in $fields.Keys) {
    $pattern = '(?m)^([ \t]*-[ \t]*' + [regex]::Escape($name) + ':)[^\r\n]*'
    $design = [regex]::Replace($design, $pattern, ('${1} ' + $fields[$name]))
}

# Archive everything before changing anything.
New-Item -ItemType Directory -Path $archive | Out-Null
foreach ($name in $names) {
    Copy-Item -LiteralPath (Join-Path $handoff $name) -Destination $archive
}
if (Test-Path -LiteralPath $statePath -PathType Leaf) {
    Copy-Item -LiteralPath $statePath -Destination $archive
}

[IO.File]::WriteAllText($designPath, $design, [Text.UTF8Encoding]::new($false))
foreach ($name in @("IMPLEMENTATION.md", "RELEASE-REVIEW.md")) {
    Copy-Item -LiteralPath (Join-Path $templates $name) -Destination (Join-Path $handoff $name) -Force
}
if (Test-Path -LiteralPath $statePath -PathType Leaf) {
    Remove-Item -LiteralPath $statePath
}

Write-Host "NEW CYCLE STARTED: revision $newRevision. Next: /flow-design"
