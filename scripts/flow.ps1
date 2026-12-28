[CmdletBinding()]
param(
    [ValidateSet(
        "Validate",
        "Status",
        "GetPaths",
        "DesignCheck",
        "FinalizeCheck",
        "SealDesign",
        "BuildCheck",
        "ReviewCheck",
        "ReviewResultCheck",
        "ApproveCheck"
    )]
    [string]$Action = "Validate",

    [string]$ProjectPath = (Get-Location).Path
)

$ErrorActionPreference = "Stop"

# FLOW controller - Version 1.6
# Validates handoff documents against the design seal and the real Git state.
# Read-only, except that SealDesign writes flow-state.json.
# Never grants authorization or changes the Git repository.

function Get-ProjectRoot([string]$StartPath) {
    $current = (Resolve-Path -LiteralPath $StartPath).Path

    while ($current) {
        if (Test-Path -LiteralPath (Join-Path $current ".opencode\flow.enabled") -PathType Leaf) {
            return $current
        }

        $parent = Split-Path -Parent $current
        if (-not $parent -or $parent -eq $current) { break }
        $current = $parent
    }

    throw "FLOW is not enabled. Run /flow-initialize first."
}

# Git is optional. Without a repository, commit fields must be NO_GIT.
function Test-GitRepository([string]$Path) {
    if (-not (Get-Command git -ErrorAction SilentlyContinue)) { return $false }

    # Under "Stop", Windows PowerShell treats Git's stderr output as fatal.
    $ErrorActionPreference = "Continue"
    $inside = & git -C $Path rev-parse --is-inside-work-tree 2>$null
    return ($LASTEXITCODE -eq 0 -and "$inside".Trim() -eq "true")
}

function Assert-Commit([string]$Value, [string]$Name) {
    if (-not $script:GitEnabled) {
        if ($Value -ne "NO_GIT") {
            throw "$Name must be NO_GIT because this project has no Git repository."
        }
        return
    }

    if ($Value -eq "NO_GIT") {
        throw "$Name is NO_GIT, but this project now has a Git repository. Commit the work, record the commit, and review it again."
    }

    if ($Value -notmatch '^[0-9a-fA-F]{40}$|^[0-9a-fA-F]{64}$') {
        throw "$Name must be a full 40- or 64-character hash."
    }
}

function Assert-GitState([string]$Root, [string]$Commit, [string]$Branch) {
    if (-not $script:GitEnabled) { return }

    $ErrorActionPreference = "Continue"

    $head = & git -C $Root rev-parse --verify HEAD 2>$null
    if ($LASTEXITCODE -ne 0) { throw "The Git repository has no commits yet." }
    if ("$head".Trim() -ne $Commit) {
        throw "Recorded commit $Commit is not the current HEAD ($("$head".Trim()))."
    }

    $current = & git -C $Root branch --show-current 2>$null
    if ("$current".Trim() -ne $Branch) {
        throw "Recorded branch '$Branch' is not the current branch '$("$current".Trim())'."
    }

    $dirty = @(& git -C $Root status --porcelain --untracked-files=all 2>$null)
    if ($LASTEXITCODE -ne 0) { throw "Cannot read the Git working tree status." }
    if ($dirty.Count -gt 0) {
        throw "Working tree is not clean: $($dirty -join '; ')"
    }
}

function Get-DesignHash([string]$Path) {
    # Normalize line endings so a Git checkout does not change the hash.
    $text = [IO.File]::ReadAllText($Path).Replace("`r`n", "`n").TrimEnd()
    $sha = [Security.Cryptography.SHA256]::Create()
    try {
        $bytes = $sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($text))
        return [BitConverter]::ToString($bytes).Replace("-", "").ToLowerInvariant()
    }
    finally {
        $sha.Dispose()
    }
}

function Assert-DesignSeal([string]$DesignPath, [string]$StatePath) {
    if (-not (Test-Path -LiteralPath $StatePath -PathType Leaf)) {
        throw "The finalized design is not sealed. Run /flow-finalize."
    }

    $state = Get-Content -LiteralPath $StatePath -Raw | ConvertFrom-Json
    if ($state.designSha256 -ne (Get-DesignHash $DesignPath)) {
        throw "DESIGN.md changed after it was finalized. Undo the change, or run /flow-next to start a new revision."
    }
}

function Get-StatusOrUnknown([string]$Path, [string]$FieldName) {
    try { return Get-DocumentStatus (Get-Content -LiteralPath $Path -Raw) $FieldName }
    catch { return "UNKNOWN" }
}

function Get-BriefState([string]$Path) {
    try {
        Assert-Text (Get-Section (Get-Content -LiteralPath $Path -Raw) "User Brief") "User Brief"
        return "PRESENT"
    }
    catch { return "MISSING" }
}

function Get-NextCommand(
    [string]$Design,
    [string]$Implementation,
    [string]$Review,
    [bool]$Pushed
) {
    if ($Design -eq "READY_FOR_REVIEW") { return "/flow-finalize" }
    if ($Design -ne "FINALIZED") { return "/flow-design" }
    if ($Implementation -ne "READY_FOR_REVIEW") { return "/flow-build" }

    switch ($Review) {
        "CHANGES_REQUIRED" { return "/flow-revise" }
        "REJECTED" { return "/flow-revise" }
        "READY_FOR_APPROVAL" { return "/flow-approve" }
        "APPROVED" {
            if ($Pushed) { return "/flow-next" }
            if ($script:GitEnabled) { return "/flow-push" }
            return "/flow-next (or add Git if you want to push)"
        }
    }

    return "/flow-review"
}

function Get-Section([string]$Content, [string]$Heading) {
    $lines = @($Content -split '\r?\n')
    $start = -1
    $level = 0

    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match '^(#{1,6})[ \t]+(.+?)[ \t]*#*[ \t]*$') {
            if ($Matches[2].Trim() -eq $Heading) {
                $start = $i + 1
                $level = $Matches[1].Length
                break
            }
        }
    }

    if ($start -lt 0) {
        throw "Required section missing: $Heading"
    }

    $body = [System.Collections.Generic.List[string]]::new()

    for ($i = $start; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match '^(#{1,6})[ \t]+') {
            if ($Matches[1].Length -le $level) {
                break
            }
        }

        $body.Add($lines[$i])
    }

    return ($body -join "`n").Trim()
}

function Get-Field([string]$Content, [string]$Name) {
    $pattern = '(?im)^[ \t]*-?[ \t]*' +
        [regex]::Escape($Name) +
        ':[ \t]*([^\r\n]*)[ \t]*$'

    $match = [regex]::Match($Content, $pattern)

    if (-not $match.Success) {
        return ""
    }

    return $match.Groups[1].Value.Trim()
}

function Assert-Text(
    [string]$Text,
    [string]$Name,
    [switch]$AllowNone
) {
    if ([string]::IsNullOrWhiteSpace($Text)) {
        throw "$Name is empty."
    }

    $value = $Text.Trim()

    if ($AllowNone -and $value -match '^(?i:none|n/?a|not applicable)\.?$') {
        return
    }

    if ($value -match '^\[[^\]]+\]$' -or
        $value -match '^(?i:describe|list explicitly|to be determined)\b') {
        throw "$Name contains an unreplaced template instruction."
    }

    # Revision numbers such as "1" are valid despite being short.
    if ($Name -match 'revision$' -and $value -match '^\d+$') {
        return
    }

    if ($value.Length -lt 3) {
        throw "$Name is insufficient."
    }
}

function Assert-Field(
    [string]$Content,
    [string]$Name,
    [switch]$AllowNone
) {
    $value = Get-Field $Content $Name

    if ([string]::IsNullOrWhiteSpace($value)) {
        throw "Required field is empty or missing: $Name"
    }

    Assert-Text $value $Name -AllowNone:$AllowNone
    return $value
}

function Get-TableCells([string]$Row) {
    $value = $Row.Trim()

    if ($value.StartsWith("|")) {
        $value = $value.Substring(1)
    }

    if ($value.EndsWith("|")) {
        $value = $value.Substring(0, $value.Length - 1)
    }

    return @($value -split '\|')
}

function Assert-Table(
    [string]$Text,
    [string]$Name,
    [switch]$AllowNone
) {
    $rows = @(
        $Text -split '\r?\n' |
        Where-Object { $_.Trim().StartsWith("|") }
    )

    if ($rows.Count -lt 2) {
        if ($AllowNone -and $Text -match '(?im)^[ \t]*None\.?[ \t]*$') {
            return
        }

        throw "$Name is missing its table header or separator."
    }

    $headers = @(Get-TableCells $rows[0])
    $separators = @(Get-TableCells $rows[1])

    if ($headers.Count -lt 2 -or $separators.Count -ne $headers.Count) {
        throw "$Name has an invalid table structure."
    }

    foreach ($cell in $headers) {
        if ([string]::IsNullOrWhiteSpace($cell)) {
            throw "$Name contains an empty column heading."
        }
    }

    foreach ($cell in $separators) {
        if ($cell.Trim() -notmatch '^:?-{3,}:?$') {
            throw "$Name has an invalid table separator."
        }
    }

    $dataRows = @($rows | Select-Object -Skip 2)

    if ($dataRows.Count -eq 0) {
        if ($AllowNone -and $Text -match '(?im)^[ \t]*None\.?[ \t]*$') {
            return
        }

        throw "$Name has no populated data row."
    }

    foreach ($row in $dataRows) {
        $cells = @(Get-TableCells $row)

        if ($cells.Count -ne $headers.Count) {
            throw "$Name contains a row with an incorrect number of columns."
        }

        foreach ($cell in $cells) {
            $value = $cell.Trim()

            if (-not $value -or $value -match '^\[[^\]]+\]$') {
                throw "$Name contains an empty or placeholder cell."
            }
        }
    }
}

function Get-DocumentStatus([string]$Content, [string]$FieldName) {
    $status = Get-Field (Get-Section $Content "Document Control") $FieldName

    if (-not $status) {
        throw "Missing document status field: $FieldName"
    }

    return $status
}

function Test-Item([scriptblock]$Check) {
    try { & $Check }
    catch { $script:Problems.Add($_.Exception.Message) }
}

function Assert-Design([string]$Path, [switch]$Finalized) {
    $content = Get-Content -LiteralPath $Path -Raw
    $control = Get-Section $content "Document Control"

    $status = Get-DocumentStatus $content "Status"

    if ($status -notin @("DRAFT", "READY_FOR_REVIEW", "FINALIZED")) {
        throw "Invalid design status: $status"
    }

    if ($Finalized -and $status -ne "FINALIZED") {
        throw "Design is not FINALIZED."
    }

    # Collect every problem, so that they can all be fixed in one pass.
    $script:Problems = [System.Collections.Generic.List[string]]::new()

    $project = Test-Item { Assert-Field $control "Project" }
    $revision = Test-Item { Assert-Field $control "Design revision" }
    $null = Test-Item { Assert-Field $control "Last updated" }
    $architect = Test-Item { Assert-Field $control "Architect" }

    Test-Item { Assert-Text (Get-Section $content "User Brief") "User Brief" }
    Test-Item { Assert-Text (Get-Section $content "1. Objective") "1. Objective" }
    Test-Item { Assert-Table (Get-Section $content "Functional Requirements") "2. Functional Requirements" }
    Test-Item { Assert-Table (Get-Section $content "Non-Functional Requirements") "2. Non-Functional Requirements" }
    Test-Item { Assert-Text (Get-Section $content "Included") "3. Scope, Included" }
    Test-Item { Assert-Text (Get-Section $content "Excluded") "3. Scope, Excluded" -AllowNone }
    Test-Item { Assert-Text (Get-Section $content "4. Architecture") "4. Architecture" }
    Test-Item { Assert-Table (Get-Section $content "5. Technical Decisions") "5. Technical Decisions" }
    Test-Item { Assert-Text (Get-Section $content "6. Interfaces and Data Flow") "6. Interfaces and Data Flow" }
    Test-Item { Assert-Text (Get-Section $content "7. User Experience") "7. User Experience" }
    Test-Item { Assert-Text (Get-Section $content "8. Constraints") "8. Constraints" -AllowNone }
    Test-Item { Assert-Table (Get-Section $content "Risks") "9. Risks" -AllowNone }
    Test-Item { Assert-Table (Get-Section $content "Open Questions") "9. Open Questions" -AllowNone }
    Test-Item { Assert-Table (Get-Section $content "10. Acceptance Criteria") "10. Acceptance Criteria" }
    Test-Item { Assert-Text (Get-Section $content "11. Implementation Plan") "11. Implementation Plan" }
    Test-Item { Assert-Table (Get-Section $content "12. Design Change History") "12. Design Change History" }

    if ($script:Problems.Count -gt 0) {
        throw "Fix all $($script:Problems.Count) problems, then check again: " + ($script:Problems -join " | ")
    }

    if ($status -in @("READY_FOR_REVIEW", "FINALIZED")) {
        $approval = Get-Section $content "13. Design Approval"

        $approvalArchitect = Assert-Field $approval "Architect"
        $architectValidation = Assert-Field $approval "Architect validation"

        if ($architectValidation -ne "YES") {
            throw "Architect validation must be YES."
        }

        $null = Assert-Field $approval "Validation date"
        $validatedRevision = Assert-Field $approval "Validated revision"
        $null = Assert-Field $approval "Validation evidence"

        if ($approvalArchitect -ne $architect) {
            throw "Approval Architect does not match Document Control."
        }

        if ($validatedRevision -ne $revision) {
            throw "Validated revision does not match design revision."
        }

        if ($status -eq "FINALIZED") {
            $userApproval = Assert-Field $approval "User approval"

            if ($userApproval -ne "YES") {
                throw "Explicit user approval must be YES."
            }

            $null = Assert-Field $approval "User approval date"
            $userApprovedRevision = Assert-Field $approval "User-approved revision"
            $null = Assert-Field $approval "User approval reference"
            $null = Assert-Field $approval "Outstanding conditions" -AllowNone

            if ($userApprovedRevision -ne $revision) {
                throw "User-approved revision does not match design revision."
            }

            $handoff = Get-Section $content "14. Handoff"

            foreach ($field in @(
                "Developer model",
                "Implementation entry point",
                "Required dependencies",
                "Required tests",
                "Restrictions",
                "Additional instructions"
            )) {
                $null = Assert-Field $handoff $field -AllowNone
            }
        }
    }

    return [PSCustomObject]@{
        Document = "DESIGN"
        Project = $project
        Status = $status
        Revision = $revision
        Architect = $architect
        Valid = $true
    }
}
function Assert-Implementation(
    [string]$Path,
    [switch]$Authorized,
    [switch]$Complete
) {
    $content = Get-Content -LiteralPath $Path -Raw
    $control = Get-Section $content "Document Control"

    $status = Get-DocumentStatus $content "Status"

    if ($status -notin @("NOT_STARTED", "IN_PROGRESS", "READY_FOR_REVIEW")) {
        throw "Invalid implementation status: $status"
    }

    if ($Complete -and $status -ne "READY_FOR_REVIEW") {
        throw "Implementation is not READY_FOR_REVIEW."
    }

    $project = Assert-Field $control "Project"
    $revision = Assert-Field $control "Design revision"
    $designReference = Assert-Field $control "Approved design reference"

    $null = Assert-Field $control "Developer"

    $authorization = Get-Section $content "1. Implementation Authorization"

    $designVerified = Get-Field $authorization "Finalized design verified"
    $userAuthorized = Get-Field $authorization "User authorization recorded"

    if ($Authorized -and $designVerified -ne "YES") {
        throw "Finalized design verification is not recorded as YES."
    }

    if ($Authorized -and $userAuthorized -ne "YES") {
        throw "User authorization is not recorded as YES."
    }

    if ($designVerified -notin @("YES", "NO") -or
        $userAuthorized -notin @("YES", "NO")) {
        throw "Implementation authorization fields must be YES or NO."
    }

    if ($Authorized) {
        $null = Assert-Field $authorization "Authorization reference"
        $null = Assert-Field $authorization "Authorized scope"
    }

    $commit = ""
    $branch = ""

    if ($Complete) {
        # Written during build, so BuildCheck must not require them.
        Assert-Text (Get-Section $content "2. Design Understanding") "Design Understanding"
        Assert-Table (Get-Section $content "3. Implementation Plan") "Implementation Plan"
        Assert-Table (Get-Section $content "4. Implementation Progress") "Implementation Progress"
        Assert-Table (Get-Section $content "5. Files Changed") "Files Changed"

        Assert-Table (Get-Section $content "6. Design Deviations") "Design Deviations" -AllowNone
        Assert-Table (Get-Section $content "7. Tests") "Tests"

        Assert-Text (Get-Section $content "8. Security and Error Handling") "Security and Error Handling"
        Assert-Table (Get-Section $content "9. Outstanding Issues") "Outstanding Issues" -AllowNone

        $completion = Get-Section $content "10. Developer Completion Report"

        foreach ($field in @(
            "Implementation summary",
            "Requirements completed",
            "Requirements not completed",
            "Tests executed",
            "Tests passed",
            "Tests failed",
            "Known limitations",
            "Outstanding issues"
        )) {
            $null = Assert-Field $completion $field -AllowNone
        }

        $git = Get-Section $content "11. Git Evidence"

        $branch = Assert-Field $git "Branch"
        $commit = Assert-Field $git "Commit hash"

        Assert-Commit $commit "Implementation commit"

        $null = Assert-Field $git "Diff reference"

        if ($script:GitEnabled -and (Get-Field $git "Working tree clean") -ne "YES") {
            throw "Working tree is not declared clean."
        }

        $reviewHandoff = Get-Section $content "12. Architectural Review Handoff"

        if ((Get-Field $reviewHandoff "Ready for review") -ne "YES") {
            throw "Developer has not declared readiness for review."
        }

        $null = Assert-Field $reviewHandoff "Developer declaration"
        $null = Assert-Field $reviewHandoff "Review instructions" -AllowNone
        $null = Assert-Field $reviewHandoff "Evidence locations"
    }

    return [PSCustomObject]@{
        Document = "IMPLEMENTATION"
        Project = $project
        Status = $status
        DesignRevision = $revision
        ApprovedDesignReference = $designReference
        Branch = $branch
        Commit = $commit
        Valid = $true
    }
}

function Assert-Review(
    [string]$Path,
    [string]$ExpectedRevision,
    [string]$ExpectedCommit,
    [switch]$Approved
) {
    $content = Get-Content -LiteralPath $Path -Raw
    $control = Get-Section $content "Document Control"

    $status = Get-DocumentStatus $content "Review status"

    if ($status -notin @(
        "NOT_REVIEWED",
        "IN_REVIEW",
        "CHANGES_REQUIRED",
        "READY_FOR_APPROVAL",
        "APPROVED",
        "REJECTED"
    )) {
        throw "Invalid review status: $status"
    }

    if ($status -in @("NOT_REVIEWED", "IN_REVIEW")) {
        throw "Review is not complete. Current status: $status"
    }

    if ($Approved -and $status -ne "APPROVED") {
        throw "Release review is not APPROVED."
    }

    $project = Assert-Field $control "Project"
    $architect = Assert-Field $control "Architect"
    $null = Assert-Field $control "Review date"

    $refs = Get-Section $content "1. Review References"

    $revision = Assert-Field $refs "Approved design revision"
    $null = Assert-Field $refs "Design reference"
    $null = Assert-Field $refs "Implementation handoff"
    $null = Assert-Field $refs "Git branch"
    $commit = Assert-Field $refs "Reviewed commit"
    $null = Assert-Field $refs "Parent commit"
    $null = Assert-Field $refs "Diff reference"

    Assert-Commit $commit "Reviewed commit"

    if ($ExpectedRevision -and $revision -ne $ExpectedRevision) {
        throw "Review design revision does not match finalized design."
    }

    if ($ExpectedCommit -and $commit -ne $ExpectedCommit) {
        throw "Reviewed commit does not match implementation commit."
    }

    $evidence = Get-Section $content "2. Review Evidence"

    foreach ($field in @(
        "Actual source diff inspected",
        "Test commands inspected",
        "Test results inspected",
        "Relevant configuration inspected",
        "Outstanding issues inspected"
    )) {
        if ((Get-Field $evidence $field) -ne "YES") {
            throw "Review evidence missing or not confirmed: $field"
        }
    }

    $checklist = Get-Section $content "3. Architectural Review Checklist"

    if ($status -in @("READY_FOR_APPROVAL", "APPROVED") -and $checklist -match '(?m)^[ \t]*-[ \t]*\[[ \t]\]') {
        throw "Architectural review checklist contains unchecked items."
    }

    Assert-Table (Get-Section $content "4. Findings") "Findings" -AllowNone
    Assert-Table (Get-Section $content "5. Requirement Verification") "Requirement Verification"
    Assert-Table (Get-Section $content "6. Test Assessment") "Test Assessment"

    $decision = Get-Section $content "7. Decision"
    $decisionValue = Assert-Field $decision "Decision"

    if ($decisionValue -ne $status) {
        throw "Review status and decision do not match."
    }

    $null = Assert-Field $decision "Rationale"
    $null = Assert-Field $decision "Conditions" -AllowNone
    $null = Assert-Field $decision "Required revisions" -AllowNone

    if ($Approved) {
        $auth = Get-Section $content "8. Architect Authorization"

        $approvalArchitect = Assert-Field $auth "Architect"
        $approvedCommit = Assert-Field $auth "Approved commit"

        if ($approvedCommit -ne $commit) {
            throw "Approved commit differs from reviewed commit."
        }

        if ($approvalArchitect -ne $architect) {
            throw "Authorization Architect does not match Document Control."
        }

        $null = Assert-Field $auth "Approval date"
        $null = Assert-Field $auth "Review revision"
        $null = Assert-Field $auth "Authorization statement"
    }

    return [PSCustomObject]@{
        Document = "RELEASE-REVIEW"
        Project = $project
        Status = $status
        DesignRevision = $revision
        Commit = $commit
        Architect = $architect
        Valid = $true
    }
}

try {
    $root = Get-ProjectRoot $ProjectPath
    $script:GitEnabled = Test-GitRepository $root
    $gitMode = if ($script:GitEnabled) { "ENABLED" } else { "NO_GIT" }
    $openCode = Join-Path $root ".opencode"
    $marker = Join-Path $openCode "flow.enabled"
    $configPath = Join-Path $openCode "flow.json"
    $statePath = Join-Path $openCode "flow-state.json"

    if (-not (Test-Path -LiteralPath $configPath -PathType Leaf)) {
        throw "FLOW configuration is missing."
    }

    $markerText = Get-Content -LiteralPath $marker -Raw

    if ($markerText -notmatch '(?m)^FLOW_ENABLED=true\s*$') {
        throw "FLOW activation marker is invalid."
    }

    $config = Get-Content -LiteralPath $configPath -Raw | ConvertFrom-Json

    if ($config.version -ne 1) {
        throw "Unsupported FLOW configuration version."
    }

    $relative = ".opencode/handoff"

    if ($config.handoff.directory) {
        $relative = [string]$config.handoff.directory
    }

    $handoff = Join-Path $root ($relative -replace '/', '\')

    $paths = [PSCustomObject]@{
        ProjectRoot = $root
        OpenCodeDirectory = $openCode
        Config = $configPath
        ActivationMarker = $marker
        State = $statePath
        HandoffDirectory = $handoff
        Design = Join-Path $handoff "DESIGN.md"
        Implementation = Join-Path $handoff "IMPLEMENTATION.md"
        ReleaseReview = Join-Path $handoff "RELEASE-REVIEW.md"
    }

    if ($Action -eq "GetPaths") {
        $paths | ConvertTo-Json -Depth 5
        exit 0
    }

    if ($Action -eq "Status") {
        $documents = @()

        foreach ($name in @("Design", "Implementation", "ReleaseReview")) {
            $path = $paths.$name
            $exists = Test-Path -LiteralPath $path -PathType Leaf
            $bytes = 0

            if ($exists) {
                $bytes = (Get-Item -LiteralPath $path).Length
            }

            $documents += [PSCustomObject]@{
                Document = $name
                Exists = $exists
                Bytes = $bytes
            }
        }

        $designStatus = Get-StatusOrUnknown $paths.Design "Status"
        $implementationStatus = Get-StatusOrUnknown $paths.Implementation "Status"
        $reviewStatus = Get-StatusOrUnknown $paths.ReleaseReview "Review status"
        $pushed = (Test-Path -LiteralPath $paths.ReleaseReview -PathType Leaf) -and
            ((Get-Content -LiteralPath $paths.ReleaseReview -Raw) -match '(?m)^## 10\. Push Record')

        [PSCustomObject]@{
            Success = $true
            ProjectRoot = $root
            Activation = "FLOW_ENABLED"
            Git = $gitMode
            Today = (Get-Date -Format "yyyy-MM-dd")
            DesignBrief = Get-BriefState $paths.Design
            DesignStatus = $designStatus
            ImplementationStatus = $implementationStatus
            ReviewStatus = $reviewStatus
            Pushed = $pushed
            NextCommand = Get-NextCommand $designStatus $implementationStatus $reviewStatus $pushed
            Config = $configPath
            HandoffDocuments = $documents
            StateFileExists = Test-Path -LiteralPath $statePath -PathType Leaf
        } | ConvertTo-Json -Depth 5

        exit 0
    }

    if ($Action -eq "Validate") {
        foreach ($path in @(
            $paths.Design,
            $paths.Implementation,
            $paths.ReleaseReview
        )) {
            if (-not (Test-Path -LiteralPath $path -PathType Leaf)) {
                throw "Required handoff missing: $path"
            }
        }

        [PSCustomObject]@{
            Success = $true
            Status = "FLOW_ENABLED"
            Git = $gitMode
            ProjectRoot = $root
            Handoff = $handoff
        } | ConvertTo-Json -Depth 5

        exit 0
    }

    $results = @()

    switch ($Action) {
        "DesignCheck" {
            $design = Assert-Design $paths.Design
            $results += $design
        }

        "FinalizeCheck" {
            $design = Assert-Design $paths.Design -Finalized
            $results += $design
        }

        "SealDesign" {
            $design = Assert-Design $paths.Design -Finalized
            $implementation = Assert-Implementation $paths.Implementation -Authorized

            if ($design.Revision -ne $implementation.DesignRevision) {
                throw "Implementation design revision does not match finalized design."
            }
            if ($design.Project -ne $implementation.Project) {
                throw "Implementation project does not match design project."
            }
            if ($implementation.Status -ne "NOT_STARTED") {
                throw "Implementation status must be NOT_STARTED when a design is finalized. Run /flow-next to start a new revision."
            }

            $state = [ordered]@{
                version = 1
                designRevision = $design.Revision
                designSha256 = Get-DesignHash $paths.Design
                sealedAt = Get-Date -Format "yyyy-MM-ddTHH:mm:ssK"
            } | ConvertTo-Json

            [IO.File]::WriteAllText($statePath, $state, [Text.UTF8Encoding]::new($false))

            $results += $design
            $results += $implementation
        }

        "BuildCheck" {
            $design = Assert-Design $paths.Design -Finalized
            Assert-DesignSeal $paths.Design $statePath
            $implementation = Assert-Implementation $paths.Implementation -Authorized

            if ($design.Revision -ne $implementation.DesignRevision) {
                throw "Implementation design revision does not match finalized design."
            }

            if ($design.Project -ne $implementation.Project) {
                throw "Implementation project does not match design project."
            }

            $results += $design
            $results += $implementation
        }

        "ReviewCheck" {
            $design = Assert-Design $paths.Design -Finalized
            $implementation = Assert-Implementation $paths.Implementation -Authorized -Complete

            if ($design.Revision -ne $implementation.DesignRevision) {
                throw "Implementation design revision does not match finalized design."
            }
            if ($design.Project -ne $implementation.Project) {
                throw "Implementation project does not match design project."
            }

            Assert-DesignSeal $paths.Design $statePath
            Assert-GitState $root $implementation.Commit $implementation.Branch

            # Pre-review validation only. The Architect has not completed review yet.
            $results += $design
            $results += $implementation
        }

        "ReviewResultCheck" {
            $design = Assert-Design $paths.Design -Finalized
            $implementation = Assert-Implementation $paths.Implementation -Authorized -Complete

            if ($design.Revision -ne $implementation.DesignRevision) {
                throw "Implementation design revision does not match finalized design."
            }

            Assert-DesignSeal $paths.Design $statePath
            Assert-GitState $root $implementation.Commit $implementation.Branch

            $review = Assert-Review $paths.ReleaseReview $design.Revision $implementation.Commit

            if ($review.Status -eq "APPROVED") {
                throw "Review cannot record APPROVED. Use READY_FOR_APPROVAL; only /flow-approve records APPROVED."
            }
            if ($design.Project -ne $review.Project) {
                throw "Review project does not match design project."
            }

            $results += $design
            $results += $implementation
            $results += $review
        }

        "ApproveCheck" {
            $design = Assert-Design $paths.Design -Finalized
            $implementation = Assert-Implementation $paths.Implementation -Authorized -Complete

            if ($design.Revision -ne $implementation.DesignRevision) {
                throw "Implementation design revision does not match finalized design."
            }

            if ($design.Project -ne $implementation.Project) {
                throw "Implementation project does not match design project."
            }

            Assert-DesignSeal $paths.Design $statePath
            Assert-GitState $root $implementation.Commit $implementation.Branch

            $review = Assert-Review `
                $paths.ReleaseReview `
                $design.Revision `
                $implementation.Commit `
                -Approved

            if ($design.Project -ne $review.Project) {
                throw "Review project does not match design project."
            }

            $results += $design
            $results += $implementation
            $results += $review
        }
    }

    [PSCustomObject]@{
        Success = $true
        Action = $Action
        Git = $gitMode
        Documents = @($results)
        AuthorizationGranted = $false
    } | ConvertTo-Json -Depth 8

    exit 0
}
catch {
    [PSCustomObject]@{
        Success = $false
        Action = $Action
        Error = $_.Exception.Message
        AuthorizationGranted = $false
    } | ConvertTo-Json -Depth 5

    exit 1
}