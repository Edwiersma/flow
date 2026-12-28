param(
    [Parameter(Mandatory = $true)]
    [ValidateSet("Prepare", "Reopen", "Ready", "Finalize", "StartReview", "Approve")]
    [string]$Action,

    [string]$ProjectPath = (Get-Location).Path
)

# Fills in the FLOW bookkeeping fields, so that the model does not have to edit them.
# Every action is checked by flow.ps1. If the check fails, the files are restored.

$ErrorActionPreference = "Stop"

$ArchitectName = "FLOW Architect (AI)"
$ArchitectModel = "ollama/qwen3-vl:30b-a3b-thinking"
$DeveloperModel = "ollama/qwen3-coder-next:latest"
$Controller = Join-Path $PSScriptRoot "flow.ps1"
$Today = Get-Date -Format "yyyy-MM-dd"
$Utf8 = [Text.UTF8Encoding]::new($false)

function Invoke-Controller([string]$Name) {
    $output = & powershell.exe -NoProfile -File $Controller -Action $Name -ProjectPath $ProjectPath
    $result = ($output -join "`n") | ConvertFrom-Json
    if ($LASTEXITCODE -ne 0) { throw $result.Error }
    return $result
}

function Find-Field([string[]]$Lines, [string]$Section, [string]$Name) {
    $inside = $false
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        if ($Lines[$i] -match '^#{1,6}[ \t]+(.+?)[ \t]*$') {
            $inside = ($Matches[1] -eq $Section)
        }
        elseif ($inside -and $Lines[$i] -match ('^[ \t]*-[ \t]*' + [regex]::Escape($Name) + ':[ \t]*(.*?)[ \t]*$')) {
            return [PSCustomObject]@{ Index = $i; Value = $Matches[1] }
        }
    }
    throw "Field '$Name' not found in section '$Section'."
}

function Get-Lines([string]$Path) {
    return , [string[]]([IO.File]::ReadAllText($Path) -split '\r?\n')
}

function Set-Field([string[]]$Lines, [string]$Section, [string]$Name, [string]$Value, [switch]$OnlyIfEmpty) {
    $field = Find-Field $Lines $Section $Name
    if ($OnlyIfEmpty -and $field.Value) { return }
    $Lines[$field.Index] = "- ${Name}: $Value".TrimEnd()
}

function Save-Lines([string]$Path, [string[]]$Lines) {
    [IO.File]::WriteAllText($Path, ($Lines -join "`n"), $Utf8)
}

try {
    $paths = Invoke-Controller "GetPaths"
    $ProjectPath = $paths.ProjectRoot
    $original = @{}
    foreach ($path in @($paths.Design, $paths.Implementation, $paths.ReleaseReview)) {
        $original[$path] = [IO.File]::ReadAllBytes($path)
    }

    $control = "Document Control"
    $approval = "13. Design Approval"
    $design = Get-Lines $paths.Design
    $designStatus = (Find-Field $design $control "Status").Value
    $revision = (Find-Field $design $control "Design revision").Value
    $check = ""

    switch ($Action) {
        "Prepare" {
            if ($designStatus -eq "DRAFT") {
                Set-Field $design $control "Project" (Split-Path -Leaf $ProjectPath) -OnlyIfEmpty
                Set-Field $design $control "Last updated" $Today
                Set-Field $design $control "Architect" $ArchitectName
                Set-Field $design $control "Architect model" $ArchitectModel
                for ($i = 0; $i -lt $design.Count; $i++) {
                    if ($design[$i] -match '^\|.*\| \[Date\] \|') {
                        $design[$i] = $design[$i].Replace("[Date]", $Today)
                    }
                }
                Save-Lines $paths.Design $design
            }
        }

        "Reopen" {
            if ($designStatus -notin @("DRAFT", "READY_FOR_REVIEW")) {
                throw "A finalized design cannot be reopened. Run /flow-next."
            }
            Set-Field $design $control "Status" "DRAFT"
            Set-Field $design $control "Validation date" ""
            Set-Field $design $approval "Architect validation" "PENDING"
            foreach ($name in @("Validation date", "Validated revision", "Validation evidence")) {
                Set-Field $design $approval $name ""
            }
            Save-Lines $paths.Design $design
        }

        "Ready" {
            if ($designStatus -ne "DRAFT") { throw "Design status is $designStatus, not DRAFT." }

            $inside = $false
            for ($i = 0; $i -lt $design.Count; $i++) {
                if ($design[$i] -match '^#{1,6}[ \t]+(.+?)[ \t]*$') {
                    $inside = ($Matches[1] -eq "5. Technical Decisions")
                }
                elseif ($inside) {
                    $design[$i] = $design[$i] -replace '\|[ \t]*Proposed[ \t]*\|[ \t]*$', '| Accepted |'
                }
            }

            Set-Field $design $control "Status" "READY_FOR_REVIEW"
            Set-Field $design $control "Last updated" $Today
            Set-Field $design $control "Architect" $ArchitectName
            Set-Field $design $control "Architect model" $ArchitectModel
            Set-Field $design $control "Validation date" $Today
            Set-Field $design $approval "Architect" $ArchitectName
            Set-Field $design $approval "Architect validation" "YES"
            Set-Field $design $approval "Validation date" $Today
            Set-Field $design $approval "Validated revision" $revision
            Set-Field $design $approval "Validation evidence" "DesignCheck passed on $Today"
            Save-Lines $paths.Design $design
            $check = "DesignCheck"
        }

        "Finalize" {
            if ($designStatus -ne "READY_FOR_REVIEW") { throw "Design status is $designStatus, not READY_FOR_REVIEW." }

            Set-Field $design $control "Status" "FINALIZED"
            Set-Field $design $approval "User approval" "YES"
            Set-Field $design $approval "User approval date" $Today
            Set-Field $design $approval "User-approved revision" $revision
            Set-Field $design $approval "User approval reference" "Approved by the user in /flow-finalize on $Today"

            $handoff = "14. Handoff"
            Set-Field $design $handoff "Developer model" $DeveloperModel
            Set-Field $design $handoff "Implementation entry point" "See 11. Implementation Plan" -OnlyIfEmpty
            Set-Field $design $handoff "Required dependencies" "See 5. Technical Decisions" -OnlyIfEmpty
            Set-Field $design $handoff "Required tests" "See 10. Acceptance Criteria" -OnlyIfEmpty
            Set-Field $design $handoff "Restrictions" "See 3. Scope and 8. Constraints" -OnlyIfEmpty
            Set-Field $design $handoff "Additional instructions" "None" -OnlyIfEmpty
            Save-Lines $paths.Design $design

            $implementation = Get-Lines $paths.Implementation
            $authorization = "1. Implementation Authorization"
            Set-Field $implementation $control "Project" (Find-Field $design $control "Project").Value
            Set-Field $implementation $control "Design revision" $revision
            Set-Field $implementation $control "Approved design reference" "DESIGN.md, revision $revision"
            Set-Field $implementation $control "Developer" $DeveloperModel
            Set-Field $implementation $authorization "Finalized design verified" "YES"
            Set-Field $implementation $authorization "User authorization recorded" "YES"
            Set-Field $implementation $authorization "Authorization reference" "Approved by the user in /flow-finalize on $Today"
            Set-Field $implementation $authorization "Authorized scope" "DESIGN.md, revision $revision, section 3. Scope"
            Save-Lines $paths.Implementation $implementation
            $check = "SealDesign"
        }

        "StartReview" {
            $null = Invoke-Controller "ReviewCheck"

            $implementation = Get-Lines $paths.Implementation
            $git = "11. Git Evidence"
            $commit = (Find-Field $implementation $git "Commit hash").Value
            $parent = "NO_GIT"
            if ($commit -ne "NO_GIT") {
                $ErrorActionPreference = "Continue"
                $parent = "$(& git -C $ProjectPath rev-parse --verify "$commit^" 2>$null)".Trim()
                if ($LASTEXITCODE -ne 0) { $parent = "None (first commit)" }
                $ErrorActionPreference = "Stop"
            }

            $review = Get-Lines $paths.ReleaseReview
            $references = "1. Review References"
            Set-Field $review $control "Review status" "IN_REVIEW"
            Set-Field $review $control "Project" (Find-Field $design $control "Project").Value
            Set-Field $review $control "Architect" $ArchitectName
            Set-Field $review $control "Review date" $Today
            Set-Field $review $references "Approved design revision" $revision
            Set-Field $review $references "Design reference" "DESIGN.md, revision $revision"
            Set-Field $review $references "Implementation handoff" "IMPLEMENTATION.md"
            Set-Field $review $references "Git branch" (Find-Field $implementation $git "Branch").Value
            Set-Field $review $references "Reviewed commit" $commit
            Set-Field $review $references "Parent commit" $parent
            Set-Field $review $references "Diff reference" (Find-Field $implementation $git "Diff reference").Value
            Save-Lines $paths.ReleaseReview $review
        }

        "Approve" {
            $review = Get-Lines $paths.ReleaseReview
            $status = (Find-Field $review $control "Review status").Value
            if ($status -ne "READY_FOR_APPROVAL") { throw "Review status is $status, not READY_FOR_APPROVAL." }

            $commit = (Find-Field $review "1. Review References" "Reviewed commit").Value
            $authorization = "8. Architect Authorization"
            Set-Field $review $control "Review status" "APPROVED"
            Set-Field $review "7. Decision" "Decision" "APPROVED"
            Set-Field $review $authorization "Architect" (Find-Field $review $control "Architect").Value
            Set-Field $review $authorization "Approved commit" $commit
            Set-Field $review $authorization "Approval date" $Today
            Set-Field $review $authorization "Review revision" $revision
            Set-Field $review $authorization "Authorization statement" "Approved for release: $commit"
            Save-Lines $paths.ReleaseReview $review
            $check = "ApproveCheck"
        }
    }

    if ($check) { $null = Invoke-Controller $check }
    $status = Invoke-Controller "Status"

    [PSCustomObject]@{
        Success = $true
        Action = $Action
        DesignStatus = $status.DesignStatus
        ImplementationStatus = $status.ImplementationStatus
        ReviewStatus = $status.ReviewStatus
        NextCommand = $status.NextCommand
    } | ConvertTo-Json
    exit 0
}
catch {
    $message = $_.Exception.Message
    if ($original) {
        foreach ($path in $original.Keys) { [IO.File]::WriteAllBytes($path, $original[$path]) }
    }

    [PSCustomObject]@{
        Success = $false
        Action = $Action
        Error = $message
        FilesChanged = $false
    } | ConvertTo-Json
    exit 1
}
