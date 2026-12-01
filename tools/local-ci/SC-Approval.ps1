# Local version of .github/workflows/SC-Approval.yml. Run it from the product repository root, or pass
# -RepositoryRoot. -CandidateArtifact is a local directory with the candidate files, not an artifact name.
# Without -Publish the approval document is prepared and the approval itself is skipped (approved_sha
# is empty). With -Publish the owner approves at an interactive terminal; the gh login must be one of
# -Approvers. No approval issue is opened, and -TimeoutMinutes is not enforced locally.
[CmdletBinding()]
param(
    [string]$ReleaseTag = '',
    [string]$ReleaseVersion = '',
    [string]$VersionFile = '',
    [string]$Approvers = 'HarrySolsem',
    [int]$MinimumApprovals = 1,
    [int]$TimeoutMinutes = 60,
    [string]$CandidateArtifact = '',
    [string]$RepositoryRoot = (Get-Location).Path,
    [switch]$Publish
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'LocalCi.psm1')
$yaml = Join-Path $PSScriptRoot '..' '..' '.github' 'workflows' 'SC-Approval.yml'
$artifactPath = if ($CandidateArtifact) { [IO.Path]::GetFullPath($CandidateArtifact) } else { '' }

Invoke-LocalCiRun -Name 'SC-Approval' -RepositoryRoot $RepositoryRoot -Publish:$Publish {
    $candidateDir = Join-Path $env:RUNNER_TEMP 'release-candidate'

    Invoke-LocalCiStep -Name 'Checkout release candidate' {
        if ((git rev-parse --is-shallow-repository) -eq 'true') { throw 'Shallow clone: the workflow uses fetch-depth 0; run git fetch --unshallow --tags.' }
        Write-Host 'Local run: uses the working tree as it is.'
    } | Out-Null

    Invoke-LocalCiStep -Name 'Download candidate artifact' -If ($CandidateArtifact -ne '') {
        if (-not (Test-Path -LiteralPath $artifactPath -PathType Container)) { throw "Candidate directory not found: $artifactPath" }
        New-Item -ItemType Directory -Path $candidateDir -Force | Out-Null
        Copy-Item -Path (Join-Path $artifactPath '*') -Destination $candidateDir -Recurse -Force
    } | Out-Null

    # Calls the local candidate-manifest action and passes its outputs on as this step's outputs.
    $candidate = Invoke-LocalCiStep -Name 'Hash candidate artifact' -If ($CandidateArtifact -ne '') {
        $result = & (Join-Path $PSScriptRoot 'actions' 'candidate-manifest.ps1') -Path $candidateDir
        foreach ($name in 'manifest', 'digest') {
            $delimiter = "EOF_$([guid]::NewGuid().ToString('N'))"
            @("$name<<$delimiter", ([string]$result.$name).TrimEnd("`n"), $delimiter) | Out-File -FilePath $env:GITHUB_OUTPUT -Append -Encoding utf8
        }
    }

    # GITHUB_WORKSPACE points at the run directory for this step, so .release-approval.md is not
    # written into the working tree; git still runs in the repository.
    $context = Invoke-LocalCiStep -Name 'Prepare approval context' -Yaml $yaml -Environment @{
        GITHUB_WORKSPACE   = (Get-LocalCiRun).Directory
        REQUESTED_TAG      = if ($ReleaseTag) { $ReleaseTag } elseif ($env:GITHUB_REF_TYPE -eq 'tag') { $env:GITHUB_REF_NAME } else { '' }
        REQUESTED_VERSION  = $ReleaseVersion
        VERSION_FILE       = $VersionFile
        APPROVERS          = $Approvers
        MINIMUM_APPROVALS  = $MinimumApprovals
        REPOSITORY         = $env:GITHUB_REPOSITORY
        RUN_ID             = $env:GITHUB_RUN_ID
        SHA                = $env:GITHUB_SHA
        REF_NAME           = $env:GITHUB_REF_NAME
        EVENT_NAME         = $env:GITHUB_EVENT_NAME
        ACTOR              = $env:GITHUB_ACTOR
        CANDIDATE_ARTIFACT = $CandidateArtifact
        CANDIDATE_MANIFEST = $candidate['manifest']
        CANDIDATE_DIGEST   = $candidate['digest']
    }
    Write-Host "Approval document: $($context['path'])"

    $approval = Invoke-LocalCiStep -Name 'Await manual approval' -RequiresPublish -DryRun {
        Write-Host "Approval request: $($context['title'])"
        Write-Host "Document: $($context['path'])"
    } {
        if ([Console]::IsInputRedirected -or -not [Environment]::UserInteractive) {
            throw 'Local approval needs the owner at an interactive terminal.'
        }
        if ($MinimumApprovals -ne 1) { throw 'Local approval supports minimum_approvals 1 only.' }
        $login = gh api user --jq .login
        if ($LASTEXITCODE -ne 0) { throw 'gh is not logged in.' }
        if ($login -notin @($Approvers -split ',' | ForEach-Object Trim)) { throw "gh user $login is not one of the approvers: $Approvers" }
        Get-Content -LiteralPath $context['path'] -Encoding utf8 | Write-Host
        $answer = (Read-Host "$($context['title']) - approve? (ja/yes, nei/no)").Trim()
        if ($answer -match '^(ja|yes|godkjenn|godkjent|approve|approved|lgtm)$') { 'approved=true' | Out-File -FilePath $env:GITHUB_OUTPUT -Append -Encoding utf8 }
        elseif ($answer -match '^(nei|no|avvis|avvist|deny|denied)$') { throw 'Release denied.' }
        else { throw "Unrecognised answer '$answer'; release not approved." }
    }

    Invoke-LocalCiStep -Name 'Verify release tag still points to the approved commit' -Yaml $yaml -If ($env:GITHUB_REF_TYPE -eq 'tag') -Environment @{
        REPOSITORY   = $env:GITHUB_REPOSITORY
        RELEASE_TAG  = $env:GITHUB_REF_NAME
        APPROVED_SHA = $env:GITHUB_SHA
    } | Out-Null

    [pscustomobject]@{
        approved_sha       = if ($approval['approved'] -eq 'true') { $env:GITHUB_SHA } else { '' }
        candidate_manifest = $candidate['manifest']
        candidate_digest   = $candidate['digest']
    }
}
