# Local version of .github/actions/release-evidence. Runs the action's own steps from action.yml
# (bash; Git Bash on Windows). RELEASE_SIGNING_KEY and RELEASE_SIGNING_PASSWORD come from
# Get-LocalCiSecret: the environment, or SecretManagement "<repo>.X" / "shared.X", and so does
# RELEASE_SIGNING_PUBLIC_KEY without -PublicKey. A missing one stops the run before the first step.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Mode,
    [Parameter(Mandatory)][string]$EvidencePath,
    [string]$ReleasePath = '',
    [string]$Product = '',
    [string]$Version = '',
    [string]$Tag = '',
    [string]$SbomArchives = '*.zip',
    [string]$CandidateDigest = '',
    [string]$PublicKey = '',
    [string]$ExpectedWorkflowRef = '',
    [string]$RepositoryRoot = (Get-Location).Path,
    [switch]$Publish
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot '..' 'LocalCi.psm1')
$actionPath = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..' '..' '..' '.github' 'actions' 'release-evidence'))
$yaml = Join-Path $actionPath 'action.yml'
$releaseDir = if ($ReleasePath) { [IO.Path]::GetFullPath($ReleasePath) } else { '' }
$evidenceDir = [IO.Path]::GetFullPath($EvidencePath)

Invoke-LocalCiRun -Name 'release-evidence' -RepositoryRoot $RepositoryRoot -Publish:$Publish {
    $publicKeyPem = if ($PublicKey) { $PublicKey } else { Get-LocalCiSecret -Name 'RELEASE_SIGNING_PUBLIC_KEY' -Required }
    $signingKey = if ($Mode -eq 'create') { Get-LocalCiSecret -Name 'RELEASE_SIGNING_KEY' -Required } else { '' }
    $signingPassword = if ($Mode -eq 'create') { Get-LocalCiSecret -Name 'RELEASE_SIGNING_PASSWORD' -Required } else { '' }
    Invoke-LocalCiStep -Name 'Install Syft and cosign' -Yaml $yaml -Environment @{ GITHUB_ACTION_PATH = $actionPath } | Out-Null

    Invoke-LocalCiStep -Name 'Create signed release evidence' -Yaml $yaml -If ($Mode -eq 'create') -Environment @{
        GITHUB_ACTION_PATH       = $actionPath
        RELEASE_DIR              = $releaseDir
        EVIDENCE_DIR             = $evidenceDir
        PRODUCT                  = $Product
        VERSION                  = $Version
        TAG                      = $Tag
        SBOM_ARCHIVES            = $SbomArchives
        CANDIDATE_DIGEST         = $CandidateDigest
        PUBLIC_KEY               = $publicKeyPem
        RELEASE_SIGNING_KEY      = $signingKey
        RELEASE_SIGNING_PASSWORD = $signingPassword
    } | Out-Null

    Invoke-LocalCiStep -Name 'Verify release evidence' -Yaml $yaml -If ($Mode -eq 'verify') -Environment @{
        GITHUB_ACTION_PATH    = $actionPath
        RELEASE_DIR           = $releaseDir
        EVIDENCE_DIR          = $evidenceDir
        PUBLIC_KEY            = $publicKeyPem
        EXPECTED_REPOSITORY   = $env:GITHUB_REPOSITORY
        EXPECTED_COMMIT       = $env:GITHUB_SHA
        EXPECTED_WORKFLOW_REF = $ExpectedWorkflowRef
    } | Out-Null

    Invoke-LocalCiStep -Name 'Reject unknown mode' -Yaml $yaml -If ($Mode -notin 'create', 'verify') | Out-Null
}
