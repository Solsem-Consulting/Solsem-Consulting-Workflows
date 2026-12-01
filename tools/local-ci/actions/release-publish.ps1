# Local version of .github/actions/release-publish. Runs the action's own steps from action.yml.
# Creating and verifying the signed evidence runs always; attaching it to the GitHub Release
# changes GitHub and runs only with -Publish.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$ReleasePath,
    [Parameter(Mandatory)][string]$Product,
    [Parameter(Mandatory)][string]$Version,
    [Parameter(Mandatory)][string]$Tag,
    [string]$SbomArchives = '*.zip',
    [Parameter(Mandatory)][string]$PublicKey,
    [string]$ReleaseAssets = '',
    [string]$MakeLatest = 'true',
    [string]$Token = '',
    [string]$RepositoryRoot = (Get-Location).Path,
    [switch]$Publish
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot '..' 'LocalCi.psm1')
$actionPath = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..' '..' '..' '.github' 'actions' 'release-publish'))
$yaml = Join-Path $actionPath 'action.yml'
$releaseDir = [IO.Path]::GetFullPath($ReleasePath)

Invoke-LocalCiRun -Name 'release-publish' -RepositoryRoot $RepositoryRoot -Publish:$Publish {
    $evidenceDir = Join-Path $env:RUNNER_TEMP 'release-evidence'
    Invoke-LocalCiStep -Name 'Install Syft and cosign' -Yaml $yaml -Environment @{ GITHUB_ACTION_PATH = $actionPath } | Out-Null

    Invoke-LocalCiStep -Name 'Create and verify signed release evidence' -Yaml $yaml -Environment @{
        GITHUB_ACTION_PATH       = $actionPath
        RELEASE_DIR              = $releaseDir
        EVIDENCE_DIR             = $evidenceDir
        PRODUCT                  = $Product
        VERSION                  = $Version
        TAG                      = $Tag
        SBOM_ARCHIVES            = $SbomArchives
        PUBLIC_KEY               = $PublicKey
        RELEASE_SIGNING_KEY      = Get-LocalCiSecret -Name 'RELEASE_SIGNING_KEY'
        RELEASE_SIGNING_PASSWORD = Get-LocalCiSecret -Name 'RELEASE_SIGNING_PASSWORD'
    } | Out-Null

    Invoke-LocalCiStep -Name 'Attach evidence to the GitHub Release' -Yaml $yaml -RequiresPublish -Environment @{
        GITHUB_ACTION_PATH = $actionPath
        GH_TOKEN           = $Token
        GH_REPO            = $env:GITHUB_REPOSITORY
        TAG                = $Tag
        RELEASE_DIR        = $releaseDir
        EVIDENCE_DIR       = $evidenceDir
        RELEASE_ASSETS     = $ReleaseAssets
        MAKE_LATEST        = $MakeLatest
    } | Out-Null
}
