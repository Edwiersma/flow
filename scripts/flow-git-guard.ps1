param(
    [string]$ProjectPath = (Get-Location).Path,
    [Parameter(Mandatory = $true)]
    [string]$Remote,
    [Parameter(Mandatory = $true)]
    [string]$Branch,
    [switch]$Execute,
    [switch]$Confirmed
)

$ErrorActionPreference = "Stop"

function Stop-Guard([string]$Message) {
    throw "FLOW PUSH BLOCKED: $Message"
}

function Get-DocumentField([string]$Content, [string]$Name) {
    $pattern = '(?im)^[ \t]*-[ \t]*' +
        [regex]::Escape($Name) +
        ':[ \t]*(.*?)[ \t]*$'

    $matches = [regex]::Matches($Content, $pattern)

    if ($matches.Count -ne 1) {
        Stop-Guard "Expected exactly one '$Name' field; found $($matches.Count)."
    }

    return $matches[0].Groups[1].Value.Trim()
}

function Invoke-Git([string[]]$Arguments) {
    # Git writes progress to stderr. Under "Stop", Windows PowerShell treats that as fatal.
    $ErrorActionPreference = "Continue"
    $output = & git -C $ProjectPath @Arguments 2>&1
    if ($LASTEXITCODE -ne 0) {
        Stop-Guard "Git command failed: git $($Arguments -join ' ')`n$($output -join "`n")"
    }
    $stdout = @($output | Where-Object { $_ -isnot [System.Management.Automation.ErrorRecord] })
    return ($stdout -join "`n").Trim()
}

if (-not (Test-Path -LiteralPath $ProjectPath -PathType Container)) {
    Stop-Guard "Project directory does not exist: $ProjectPath"
}

$ProjectPath = (Resolve-Path -LiteralPath $ProjectPath).Path

$marker = Join-Path $ProjectPath ".opencode\flow.enabled"

$handoffRelative = ".opencode/handoff"
$flowConfigPath = Join-Path $ProjectPath ".opencode\flow.json"
if (Test-Path -LiteralPath $flowConfigPath -PathType Leaf) {
    $flowConfig = Get-Content -LiteralPath $flowConfigPath -Raw | ConvertFrom-Json
    if ($flowConfig.handoff.directory) {
        $handoffRelative = [string]$flowConfig.handoff.directory
    }
}

$handoffPath = Join-Path $ProjectPath ($handoffRelative -replace '/', '\')
$reviewPath = Join-Path $handoffPath "RELEASE-REVIEW.md"
$implementationPath = Join-Path $handoffPath "IMPLEMENTATION.md"

if (-not (Test-Path -LiteralPath $marker -PathType Leaf)) {
    Stop-Guard "FLOW activation marker is missing."
}

if ((Get-Content -LiteralPath $marker -Raw) -notmatch '(?m)^FLOW_ENABLED=true\s*$') {
    Stop-Guard "FLOW activation marker is invalid."
}

foreach ($path in @($reviewPath, $implementationPath)) {
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) {
        Stop-Guard "Required handoff document is missing: $path"
    }
}

$review = Get-Content -LiteralPath $reviewPath -Raw
$implementation = Get-Content -LiteralPath $implementationPath -Raw

$status = Get-DocumentField $review "Review status"
$reviewedCommit = Get-DocumentField $review "Reviewed commit"
$reviewBranch = Get-DocumentField $review "Git branch"

# "Architect" also appears under Document Control, so read the authorization section only.
$authSection = [regex]::Match($review, '(?ms)^##[ \t]+8\. Architect Authorization[ \t]*\r?$(.*?)(?=^##[ \t]|\z)')
if (-not $authSection.Success) {
    Stop-Guard "Architect Authorization section is missing."
}
$authText = $authSection.Groups[1].Value

$approvedCommit = Get-DocumentField $authText "Approved commit"
$architect = Get-DocumentField $authText "Architect"
$approvalDate = Get-DocumentField $authText "Approval date"
$authorization = Get-DocumentField $authText "Authorization statement"
$implementationCommit = Get-DocumentField $implementation "Commit hash"

if ($status -ne "APPROVED") {
    Stop-Guard "Release review status is '$status', not APPROVED."
}

if ([string]::IsNullOrWhiteSpace($architect) -or
    [string]::IsNullOrWhiteSpace($approvalDate) -or
    [string]::IsNullOrWhiteSpace($authorization)) {
    Stop-Guard "Architect release authorization fields are incomplete."
}

if ($approvedCommit -eq "NO_GIT") {
    Stop-Guard "This work was approved without Git. Add Git, commit through /flow-revise, then review and approve that commit before pushing."
}

if ($approvedCommit -notmatch '^(?:[0-9a-fA-F]{40}|[0-9a-fA-F]{64})$') {
    Stop-Guard "Approved commit is not a full Git hash."
}

if ($approvedCommit -ne $reviewedCommit -or
    $approvedCommit -ne $implementationCommit) {
    Stop-Guard "Approved, reviewed, and implementation commits do not match."
}

$controller = Join-Path $PSScriptRoot "flow.ps1"
$approveOutput = & powershell.exe -NoProfile -File $controller -Action ApproveCheck -ProjectPath $ProjectPath
if ($LASTEXITCODE -ne 0) {
    Stop-Guard "ApproveCheck failed: $($approveOutput -join "`n")"
}

$head = Invoke-Git @("rev-parse", "HEAD")
$currentBranch = Invoke-Git @("branch", "--show-current")

if ($head -ne $approvedCommit) {
    Stop-Guard "Local HEAD does not equal the approved commit."
}

if ($currentBranch -ne $reviewBranch -or $currentBranch -ne $Branch) {
    Stop-Guard "Current, reviewed, and requested target branches do not match."
}

$dirty = Invoke-Git @("status", "--porcelain", "--untracked-files=all")
if (-not [string]::IsNullOrWhiteSpace($dirty)) {
    Stop-Guard "Working tree or index is not clean.`n$dirty"
}

$null = Invoke-Git @("remote", "get-url", $Remote)
$remoteUrl = Invoke-Git @("remote", "get-url", $Remote)

$localCommit = Invoke-Git @("rev-parse", "--verify", "$approvedCommit^{commit}")
if ($localCommit -ne $approvedCommit) {
    Stop-Guard "Approved commit does not resolve to the expected local commit."
}

$remoteResult = Invoke-Git @("ls-remote", "--heads", $Remote, "refs/heads/$Branch")

$remoteLine = ($remoteResult | Select-Object -First 1)
$remoteHead = ""
if ($remoteLine) {
    $remoteHead = ($remoteLine -split '\s+')[0]
}

if ($remoteHead -eq $approvedCommit) {
    Stop-Guard "The remote already points to the approved commit. No push is needed."
}

if ($remoteHead) {
    & git -C $ProjectPath merge-base --is-ancestor $remoteHead $approvedCommit
    if ($LASTEXITCODE -ne 0) {
        Stop-Guard "Remote branch is not an ancestor of the approved commit. A normal push cannot safely proceed."
    }
}

Write-Host ""
Write-Host "FLOW PUSH CHECKS PASSED" -ForegroundColor Green
Write-Host "Project:       $ProjectPath"
Write-Host "Remote:        $Remote"
Write-Host "Remote URL:    $remoteUrl"
Write-Host "Target branch: $Branch"
Write-Host "Approved SHA:  $approvedCommit"
Write-Host "Local HEAD:    $head"
Write-Host "Working tree:  CLEAN"
Write-Host "Force push:    PROHIBITED"
Write-Host ""

if (-not $Execute) {
    Write-Host "PREPARE ONLY. No push was performed."
    Write-Host "After explicit user approval, rerun with -Execute -Confirmed."
    exit 0
}

if (-not $Confirmed) {
    Stop-Guard "Execution requires -Confirmed after explicit user approval of this exact push."
}

Write-Host "Pushing approved commit..."
$pushOutput = Invoke-Git @(
    "push",
    $Remote,
    "${approvedCommit}:refs/heads/${Branch}"
)
Write-Host $pushOutput

$verifyResult = Invoke-Git @("ls-remote", "--heads", $Remote, "refs/heads/$Branch")

$verifyLine = ($verifyResult | Select-Object -First 1)
$verifiedRemoteHead = ""
if ($verifyLine) {
    $verifiedRemoteHead = ($verifyLine -split '\s+')[0]
}

if ($verifiedRemoteHead -ne $approvedCommit) {
    Stop-Guard "Remote branch does not point to the exact approved commit."
}

$headAfter = Invoke-Git @("rev-parse", "HEAD")
if ($headAfter -ne $approvedCommit) {
    Stop-Guard "Local HEAD changed during push verification."
}

$record = @"

## 10. Push Record

- Push status: VERIFIED
- Push date: $(Get-Date -Format "yyyy-MM-dd HH:mm:ss K")
- Remote: $Remote
- Remote URL: $remoteUrl
- Target branch: $Branch
- Pushed commit: $approvedCommit
- Remote verification: PASSED
- Local HEAD verification: PASSED
- Push method: Normal Git push; no force option
"@

Add-Content -LiteralPath $reviewPath -Value $record -Encoding UTF8

Write-Host ""
Write-Host "PUSH VERIFIED: remote branch points to the approved commit." -ForegroundColor Green
Write-Host "Push record appended to RELEASE-REVIEW.md."