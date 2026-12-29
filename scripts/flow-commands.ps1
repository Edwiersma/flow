# FLOW command linker
#
# Deployment model: clone this repository as the "flow" folder inside an
# OpenCode configuration directory, for example:
#
#   C:\Users\<you>\.config\opencode\flow     (global commands)
#   <project>\.opencode\flow                  (project commands)
#
# Then run this script once:
#
#   & "$env:USERPROFILE\.config\opencode\flow\scripts\flow-commands.ps1"
#
# It creates a symbolic link in the parent commands directory for every
# file in <flow>\commands, so OpenCode discovers the FLOW slash commands.
# All paths are derived from this script's own location; nothing is
# hard coded. Existing files are never touched unless -Force is given.
#
# Windows note: creating symbolic links requires Developer Mode
# (Settings > Privacy & security > For developers) or an elevated shell.

[CmdletBinding()]
param(
    # Replace entries in the commands directory that are not already the
    # correct symbolic link (e.g. stale regular-file copies from an
    # earlier install).
    [switch]$Force
)

$ErrorActionPreference = "Stop"

# ------------------------------------------------------------
# SYMLINK CAPABILITY PROBE
# Creating symbolic links can require elevation or Developer Mode.
# Probe once, up front, so a blocked run never touches existing files.
# ------------------------------------------------------------

function Test-SymlinkCapability {
    $probeDir = Join-Path $env:TEMP ("flow-symlink-probe-" + [guid]::NewGuid().ToString("N"))
    New-Item -ItemType Directory -Path $probeDir -ErrorAction Stop | Out-Null
    try {
        $probeSource = Join-Path $probeDir "source.txt"
        $probeLink = Join-Path $probeDir "link.txt"
        Set-Content -LiteralPath $probeSource -Value "probe" -ErrorAction Stop
        New-Item -ItemType SymbolicLink -Path $probeLink -Value $probeSource -ErrorAction Stop | Out-Null
        return $true
    }
    catch {
        return $false
    }
    finally {
        Remove-Item -LiteralPath $probeDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}

# ------------------------------------------------------------
# DERIVE PATHS FROM THE SCRIPT'S OWN LOCATION
# ------------------------------------------------------------

# This script lives in <flow>\scripts, so:
$FlowRoot = Split-Path -Parent $PSScriptRoot    # the cloned 'flow' folder
$ConfigRoot = Split-Path -Parent $FlowRoot      # its parent: the OpenCode config dir

$FlowLeaf = Split-Path -Leaf $FlowRoot
if ($FlowLeaf -notmatch '^flow$') {
    Write-Warning (("The folder containing 'scripts' is named '{0}', not 'flow'. " +
        "Commands will still be linked from its parent '{1}', but normally you " +
        "clone this repository as a folder named 'flow'.") -f $FlowLeaf, $ConfigRoot)
}

$SourceCommands = Join-Path $FlowRoot "commands"
$TargetCommands = Join-Path $ConfigRoot "commands"

if (-not (Test-Path -LiteralPath $SourceCommands -PathType Container)) {
    throw "Commands folder not found: $SourceCommands"
}

$CommandFiles = @(Get-ChildItem -LiteralPath $SourceCommands -File)
if ($CommandFiles.Count -eq 0) {
    throw "No command files found in: $SourceCommands"
}

if (-not (Test-SymlinkCapability)) {
    Write-Host ""
    Write-Host "ERROR: symbolic links cannot be created from this session." -ForegroundColor Red
    Write-Host "Enable Developer Mode (Settings > Privacy & security > For developers)"
    Write-Host "or run this script from an elevated shell, then run it again."
    Write-Host "No files were changed."
    exit 1
}

if (-not (Test-Path -LiteralPath $TargetCommands -PathType Container)) {
    New-Item -ItemType Directory -Path $TargetCommands | Out-Null
    Write-Host "Created commands directory: $TargetCommands"
}

Write-Host "FLOW commands source : $SourceCommands"
Write-Host "OpenCode commands dir: $TargetCommands"

# ------------------------------------------------------------
# LINK EACH COMMAND FILE
# ------------------------------------------------------------

$created = 0
$alreadyLinked = 0
$conflicts = 0
$failed = 0

foreach ($file in $CommandFiles) {
    $target = Join-Path $TargetCommands $file.Name
    $existing = Get-Item -LiteralPath $target -Force -ErrorAction SilentlyContinue

    if ($existing) {
        if ($existing.LinkType -eq 'SymbolicLink') {
            $linkTarget = [string]@($existing.Target)[0]
            if ($linkTarget -and ($linkTarget -eq $file.FullName)) {
                $alreadyLinked++
                continue
            }
            if (-not $Force) {
                $conflicts++
                Write-Warning (("'{0}' is a symbolic link pointing elsewhere; " +
                    "re-run with -Force to replace it.") -f $file.Name)
                continue
            }
            Remove-Item -LiteralPath $target -Force
        }
        else {
            if (-not $Force) {
                $conflicts++
                Write-Warning (("'{0}' already exists and is not a symbolic link; " +
                    "re-run with -Force to replace it.") -f $file.Name)
                continue
            }
            Remove-Item -LiteralPath $target -Force -Recurse
        }
    }

    try {
        New-Item -ItemType SymbolicLink -Path $target -Value $file.FullName | Out-Null
        $created++
    }
    catch {
        $failed++
        Write-Warning ("Failed to link '{0}': {1}" -f $file.Name, $_.Exception.Message)
    }
}

# ------------------------------------------------------------
# SUMMARY
# ------------------------------------------------------------

Write-Host ""
Write-Host ("Commands linked: {0} new, {1} already linked, {2} skipped (conflicts), {3} failed." -f `
    $created, $alreadyLinked, $conflicts, $failed)

if ($failed -gt 0) {
    Write-Host ""
    Write-Host "If linking failed with a privilege error, enable Developer Mode"
    Write-Host "(Settings > Privacy & security > For developers) or run from an"
    Write-Host "elevated shell, then re-run this script."
    exit 1
}

exit 0