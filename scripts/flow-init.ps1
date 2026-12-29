[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$ProjectPath,

    [switch]$Confirmed
)

$ErrorActionPreference = "Stop"

# ------------------------------------------------------------
# SELF-INSTALL
# This repository is the source of truth for the FLOW scripts and
# templates. Running this script installs or refreshes the global
# copy, so a first run on a new machine needs no prior installation.
# ------------------------------------------------------------

$RepoRoot = Split-Path -Parent $PSScriptRoot
$RepoScripts = Join-Path $RepoRoot "scripts"
$RepoTemplates = Join-Path $RepoRoot "templates"
$RepoCommands = Join-Path $RepoRoot "commands"

if (-not (Test-Path -LiteralPath $RepoScripts -PathType Container)) {
    throw "FLOW repository scripts directory is missing: $RepoScripts"
}

$FlowRoot = Join-Path $env:USERPROFILE ".config\opencode\flow"
$GlobalScripts = Join-Path $FlowRoot "scripts"
$TemplateRoot = Join-Path $FlowRoot "templates"
$GlobalCommandsFolder = Join-Path $FlowRoot "commands"
$GlobalCommands = Join-Path $env:USERPROFILE ".config\opencode\commands"

New-Item -ItemType Directory -Force -Path $GlobalScripts, $TemplateRoot | Out-Null

# Skip copying when this script already runs from the global install.
$RunningFromGlobal = $true
if ((Split-Path -LiteralPath $PSScriptRoot).TrimEnd('\') -ne $GlobalScripts.TrimEnd('\')) {
    $RunningFromGlobal = $false
    Get-ChildItem -LiteralPath $RepoScripts -Filter *.ps1 -File | ForEach-Object {
        Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $GlobalScripts $_.Name) -Force
    }
    if (Test-Path -LiteralPath $RepoCommands -PathType Container) {
        New-Item -ItemType Directory -Force -Path $GlobalCommandsFolder | Out-Null
        Get-ChildItem -LiteralPath $RepoCommands -Filter *.md -File | ForEach-Object {
            Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $GlobalCommandsFolder $_.Name) -Force
        }
    }
}

if (-not $RunningFromGlobal) {
    Copy-Item -Path (Join-Path $RepoTemplates "*") -Destination $TemplateRoot -Recurse -Force
}

# ------------------------------------------------------------
# PROJECT VALIDATION
# ------------------------------------------------------------

if (-not (Test-Path -LiteralPath $ProjectPath -PathType Container)) {
    throw "Project directory does not exist: $ProjectPath"
}

$ProjectRoot = (Resolve-Path -LiteralPath $ProjectPath).Path
$GlobalRoot = (Resolve-Path -LiteralPath (Join-Path $env:USERPROFILE ".config\opencode")).Path

# Git is optional and can be added later. Only the push phase requires it.
$GitEnabled = $false
if (Get-Command git -ErrorAction SilentlyContinue) {
    # Under "Stop", Windows PowerShell treats Git's stderr output as fatal.
    $ErrorActionPreference = "Continue"
    $InsideWorkTree = & git -C $ProjectRoot rev-parse --is-inside-work-tree 2>$null
    $GitEnabled = ($LASTEXITCODE -eq 0 -and "$InsideWorkTree".Trim() -eq "true")
    $ErrorActionPreference = "Stop"
}

if ($ProjectRoot.TrimEnd('\') -eq $GlobalRoot.TrimEnd('\')) {
    throw "Cannot initialize the global OpenCode configuration as a project."
}

$OpenCodeDirectory = Join-Path $ProjectRoot ".opencode"
$HandoffDirectory = Join-Path $OpenCodeDirectory "handoff"
$FlowProjectDirectory = Join-Path $OpenCodeDirectory "flow"
$ActivationMarker = Join-Path $OpenCodeDirectory "flow.enabled"
$ProjectAgents = Join-Path $ProjectRoot "AGENTS.md"
$FlowAgents = Join-Path $FlowProjectDirectory "AGENTS.md"

# ------------------------------------------------------------
# TEMPLATE DEFINITIONS
# ------------------------------------------------------------

$FilesToCopy = @(
    @{
        Source = Join-Path $TemplateRoot "flow.json"
        Target = Join-Path $OpenCodeDirectory "flow.json"
    },
    @{
        Source = Join-Path $TemplateRoot "AGENTS.md"
        Target = $FlowAgents
    },
    @{
        Source = Join-Path $TemplateRoot "handoff\DESIGN.md"
        Target = Join-Path $HandoffDirectory "DESIGN.md"
    },
    @{
        Source = Join-Path $TemplateRoot "handoff\IMPLEMENTATION.md"
        Target = Join-Path $HandoffDirectory "IMPLEMENTATION.md"
    },
    @{
        Source = Join-Path $TemplateRoot "handoff\RELEASE-REVIEW.md"
        Target = Join-Path $HandoffDirectory "RELEASE-REVIEW.md"
    }
)

$BeginMarker = "<!-- FLOW:BEGIN -->"
$EndMarker = "<!-- FLOW:END -->"

$FlowReference = @'
<!-- FLOW:BEGIN -->
## FLOW workflow instructions

When a `/flow-*` command is invoked in this FLOW-enabled project, read and follow `.opencode/flow/AGENTS.md` before performing the workflow action.

Do not perform FLOW actions unless `.opencode/flow.enabled` exists and contains `FLOW_ENABLED=true`.
<!-- FLOW:END -->
'@

# ------------------------------------------------------------
# VALIDATE SOURCE TEMPLATES
# No project changes before all preflight checks pass.
# ------------------------------------------------------------

foreach ($file in $FilesToCopy) {
    if (-not (Test-Path -LiteralPath $file.Source -PathType Leaf)) {
        throw "Required template missing: $($file.Source)"
    }
}

# ------------------------------------------------------------
# VALIDATE EXISTING DESTINATIONS
# ------------------------------------------------------------

foreach ($file in $FilesToCopy) {
    if (Test-Path -LiteralPath $file.Target) {
        if (-not (Test-Path -LiteralPath $file.Target -PathType Leaf)) {
            throw "Destination exists but is not a file: $($file.Target)"
        }
    }
}

foreach ($directory in @(
    $OpenCodeDirectory,
    $HandoffDirectory,
    $FlowProjectDirectory
)) {
    if ((Test-Path -LiteralPath $directory) -and
        -not (Test-Path -LiteralPath $directory -PathType Container)) {
        throw "Expected a directory but found another item: $directory"
    }
}

# ------------------------------------------------------------
# VALIDATE ROOT AGENTS.MD BEFORE ANY CHANGES
# ------------------------------------------------------------

$RootAgentsExists = Test-Path -LiteralPath $ProjectAgents -PathType Leaf
$RootAgentsContent = ""

if (Test-Path -LiteralPath $ProjectAgents) {
    if (-not $RootAgentsExists) {
        throw "Root AGENTS.md exists but is not a file."
    }

    $RootAgentsContent = Get-Content -LiteralPath $ProjectAgents -Raw -Encoding UTF8

    $HasBegin = $RootAgentsContent.Contains($BeginMarker)
    $HasEnd = $RootAgentsContent.Contains($EndMarker)

    if ($HasBegin -xor $HasEnd) {
        throw "Incomplete FLOW reference markers in root AGENTS.md. No changes made."
    }
}

# ------------------------------------------------------------
# VALIDATE EXISTING ACTIVATION MARKER
# ------------------------------------------------------------

$MarkerExists = Test-Path -LiteralPath $ActivationMarker -PathType Leaf

if (Test-Path -LiteralPath $ActivationMarker) {
    if (-not $MarkerExists) {
        throw "FLOW activation marker exists but is not a file."
    }

    $MarkerContent = Get-Content -LiteralPath $ActivationMarker -Raw

    if ($MarkerContent -notmatch '(?m)^FLOW_ENABLED=true\s*$') {
        throw "Existing FLOW activation marker is invalid or disabled. No changes made."
    }
}

# ------------------------------------------------------------
# CONFIRMATION
# ------------------------------------------------------------

Write-Host ""
Write-Host "FLOW PROJECT INITIALIZATION" -ForegroundColor Cyan
Write-Host "Project: $ProjectRoot"
Write-Host ""

Write-Host "Missing template files to install:"

$MissingTargets = @(
    $FilesToCopy | Where-Object {
        -not (Test-Path -LiteralPath $_.Target -PathType Leaf)
    }
)

if ($MissingTargets.Count) {
    $MissingTargets | ForEach-Object {
        Write-Host "  $($_.Target)"
    }
}
else {
    Write-Host "  None"
}

Write-Host ""
Write-Host "Existing project files will be preserved."
Write-Host "An outdated .opencode\flow\AGENTS.md will be updated, keeping the old copy."
Write-Host "A FLOW reference will be appended to root AGENTS.md if needed."
if (-not $RunningFromGlobal) {
    Write-Host "The global FLOW scripts and templates will be refreshed from the repository."
}
if ($GitEnabled) {
    Write-Host "The project .gitignore will list the FLOW churn files, and tracked churn files will be untracked."
}
Write-Host "FLOW commands will be copied from $GlobalCommands into .opencode\commands."
Write-Host "The activation marker will be created after successful verification."
Write-Host ""

if (-not $Confirmed) {
    if ([Environment]::UserInteractive -and
        -not [Console]::IsInputRedirected) {

        $Confirmation = Read-Host "Initialize or repair FLOW in this project? (yes/no)"

        if ($Confirmation -notmatch '^(yes|y)$') {
            Write-Host "Initialization cancelled." -ForegroundColor Yellow
            exit 0
        }
    }
    else {
        throw @"
Interactive confirmation is unavailable.

Obtain explicit user approval, then run:

& "$env:USERPROFILE\.config\opencode\flow\scripts\flow-init.ps1" -ProjectPath (Get-Location).Path -Confirmed

No project files have been changed.
"@
    }
}

# ------------------------------------------------------------
# INITIALIZATION
# ------------------------------------------------------------

$Created = [System.Collections.Generic.List[string]]::new()
$Existing = [System.Collections.Generic.List[string]]::new()

New-Item -ItemType Directory -Force -Path @(
    $OpenCodeDirectory,
    $HandoffDirectory,
    $FlowProjectDirectory
) | Out-Null

# ------------------------------------------------------------
# INSTALL MISSING TEMPLATE FILES
# ------------------------------------------------------------

foreach ($file in $FilesToCopy) {
    if (Test-Path -LiteralPath $file.Target -PathType Leaf) {
        # The shared FLOW rules belong to FLOW, so keep them in step with the global copy.
        if ($file.Target -eq $FlowAgents -and
            (Get-FileHash -LiteralPath $file.Source).Hash -ne (Get-FileHash -LiteralPath $file.Target).Hash) {

            $Previous = Join-Path $FlowProjectDirectory "AGENTS.previous.md"
            Copy-Item -LiteralPath $file.Target -Destination $Previous -Force -ErrorAction Stop
            Copy-Item -LiteralPath $file.Source -Destination $file.Target -Force -ErrorAction Stop
            $Created.Add("$($file.Target) (updated; old copy in AGENTS.previous.md)")
        }
        else {
            $Existing.Add($file.Target)
        }
    }
    else {
        Copy-Item -LiteralPath $file.Source -Destination $file.Target -ErrorAction Stop
        $Created.Add($file.Target)
    }
}

# ------------------------------------------------------------
# INSTALL ROOT AGENTS.MD FLOW REFERENCE
# ------------------------------------------------------------

if (-not $RootAgentsExists) {
    Set-Content -LiteralPath $ProjectAgents -Value $FlowReference -Encoding UTF8
    $Created.Add($ProjectAgents)
}
elseif (-not $RootAgentsContent.Contains($BeginMarker)) {
    $UpdatedContent = $RootAgentsContent.TrimEnd() + "`r`n`r`n" + $FlowReference + "`r`n"

    [System.IO.File]::WriteAllText(
        $ProjectAgents,
        $UpdatedContent,
        [System.Text.UTF8Encoding]::new($false)
    )

    $Created.Add("$ProjectAgents (FLOW reference appended)")
}
else {
    $Existing.Add($ProjectAgents)
}

# ------------------------------------------------------------
# SYNC FLOW COMMANDS FROM THE GLOBAL INSTALL
# The global commands folder is the source of truth for the
# project. The user copies refactored commands there once; this
# script never pushes repository commands to the global folder.
# ------------------------------------------------------------

$ProjectCommands = Join-Path $OpenCodeDirectory "commands"
New-Item -ItemType Directory -Force -Path $ProjectCommands | Out-Null

$GlobalCommandFiles = @(Get-ChildItem -LiteralPath $GlobalCommands -Filter "flow-*.md" -File -ErrorAction SilentlyContinue)

foreach ($commandFile in $GlobalCommandFiles) {
    Copy-Item -LiteralPath $commandFile.FullName -Destination (Join-Path $ProjectCommands $commandFile.Name) -Force
    $Created.Add("$ProjectCommands\$($commandFile.Name)")
}

# ------------------------------------------------------------
# VERIFY ALL FILES BEFORE ACTIVATION
# ------------------------------------------------------------

$Missing = [System.Collections.Generic.List[string]]::new()

foreach ($file in $FilesToCopy) {
    if (-not (Test-Path -LiteralPath $file.Target -PathType Leaf)) {
        $Missing.Add($file.Target)
    }
}

if (-not (Test-Path -LiteralPath $ProjectAgents -PathType Leaf)) {
    $Missing.Add($ProjectAgents)
}
else {
    $FinalAgentsContent = Get-Content -LiteralPath $ProjectAgents -Raw -Encoding UTF8

    if (-not (
        $FinalAgentsContent.Contains($BeginMarker) -and
        $FinalAgentsContent.Contains($EndMarker)
    )) {
        $Missing.Add("FLOW reference in root AGENTS.md")
    }
}

if ($Missing.Count -gt 0) {
    Write-Host ""
    Write-Host "Initialization incomplete. Activation was not created." -ForegroundColor Red

    $Missing | ForEach-Object {
        Write-Host "  $_"
    }

    exit 1
}

# ------------------------------------------------------------
# CONFIGURE PROJECT GITIGNORE (ONLY WHEN THE PROJECT USES GIT)
# The churn files change every cycle, so they must not be tracked.
# DESIGN.md stays tracked: it is the authorized design record.
# ------------------------------------------------------------

if ($GitEnabled) {
    $GitignorePath = Join-Path $ProjectRoot ".gitignore"
    $GitignoreEntries = @(
        ".opencode/handoff/IMPLEMENTATION.md",
        ".opencode/handoff/RELEASE-REVIEW.md",
        ".opencode/flow-state.json",
        ".opencode/flow.enabled"
    )

    $ExistingIgnore = @()
    if (Test-Path -LiteralPath $GitignorePath -PathType Leaf) {
        $ExistingIgnore = @(Get-Content -LiteralPath $GitignorePath)
    }

    $MissingIgnore = @($GitignoreEntries | Where-Object { $ExistingIgnore -notcontains $_ })

    if ($MissingIgnore.Count) {
        $IgnoreText = ($ExistingIgnore + $MissingIgnore) -join "`r`n"
        [System.IO.File]::WriteAllText(
            $GitignorePath,
            $IgnoreText + "`r`n",
            [System.Text.UTF8Encoding]::new($false)
        )
        $Created.Add("$GitignorePath (added: $($MissingIgnore -join ', '))")
    }

    # Untrack churn files that were committed before .gitignore existed.
    # This only removes them from the index; the working files stay.
    $ErrorActionPreference = "Continue"
    foreach ($Entry in $GitignoreEntries) {
        $Tracked = & git -C $ProjectRoot ls-files -- $Entry 2>$null
        if ("$Tracked".Trim()) {
            & git -C $ProjectRoot rm --cached --quiet -- $Entry 2>$null
            if ($LASTEXITCODE -ne 0) {
                throw "Failed to untrack $Entry. Run 'git rm --cached $Entry' manually."
            }
            $Created.Add("Untracked from Git index: $Entry")
        }
    }
    $ErrorActionPreference = "Stop"
}

# ------------------------------------------------------------
# CREATE ACTIVATION MARKER LAST
# ------------------------------------------------------------

if (-not $MarkerExists) {
    $MarkerContent = @"
FLOW_ENABLED=true
INITIALIZED=$(Get-Date -Format "yyyy-MM-ddTHH:mm:ssK")
PROJECT=$ProjectRoot
"@

    Set-Content -LiteralPath $ActivationMarker -Value $MarkerContent -Encoding UTF8
    $Created.Add($ActivationMarker)
}
else {
    $Existing.Add($ActivationMarker)
}

# ------------------------------------------------------------
# VERIFY ACTIVATION
# ------------------------------------------------------------

$FinalMarker = Get-Content -LiteralPath $ActivationMarker -Raw

if ($FinalMarker -notmatch '(?m)^FLOW_ENABLED=true\s*$') {
    throw "Final activation marker verification failed."
}

# ------------------------------------------------------------
# REPORT
# ------------------------------------------------------------

Write-Host ""
Write-Host "INITIALIZATION REPORT" -ForegroundColor Cyan

Write-Host ""
Write-Host "Created:" -ForegroundColor Green

if ($Created.Count) {
    $Created | ForEach-Object { Write-Host "  $_" }
}
else {
    Write-Host "  None"
}

Write-Host ""
Write-Host "Already existed (preserved):" -ForegroundColor Yellow

if ($Existing.Count) {
    $Existing | ForEach-Object { Write-Host "  $_" }
}
else {
    Write-Host "  None"
}

Write-Host ""
Write-Host "FLOW INITIALIZATION SUCCESSFUL" -ForegroundColor Green
Write-Host "Project: $ProjectRoot"
Write-Host "Activation: FLOW_ENABLED=true"

if ($GlobalCommandFiles.Count) {
    Write-Host "Commands: $($GlobalCommandFiles.Count) flow command(s) synced from the global install"
}
else {
    Write-Host "Commands: NONE - no flow-*.md commands found in $GlobalCommands." -ForegroundColor Yellow
    Write-Host "  Run the linker once to create them (needs Developer Mode or an elevated shell):" -ForegroundColor Yellow
    Write-Host "    & `"$env:USERPROFILE\.config\opencode\flow\scripts\flow-commands.ps1`"" -ForegroundColor Yellow
    Write-Host "  Then run /flow-initialize again for this project." -ForegroundColor Yellow
}

if ($GitEnabled) {
    Write-Host "Git: ENABLED"
}
else {
    Write-Host "Git: NO_GIT (optional; after adding Git, run /flow-initialize again)"
}