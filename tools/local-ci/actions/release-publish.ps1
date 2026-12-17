# Local version of .github/actions/release-publish. Runs the action's own steps from action.yml.
# Creating and verifying the signed evidence runs always; attaching it to the GitHub Release
# changes GitHub and runs only with -Publish; without it the dry run lists what would be attached.
# Signing secrets, and RELEASE_SIGNING_PUBLIC_KEY without -PublicKey, come from Get-LocalCiSecret.
# -PublicKey also takes the lines `gh variable get RELEASE_SIGNING_PUBLIC_KEY` returns (string[]) and joins them.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$ReleasePath,
    [Parameter(Mandatory)][string]$Product,
    [Parameter(Mandatory)][string]$Version,
    [Parameter(Mandatory)][string]$Tag,
    [string]$SbomArchives = '*.zip',
    [string[]]$PublicKey = @(),
    [string]$ReleaseAssets = '',
    [string]$MakeLatest = 'true',
    [ValidateSet('auto', 'true', 'false')][string]$Prerelease = 'auto',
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
    $publicKeyPem = if ($PublicKey -join '') { $PublicKey -join "`n" } else { Get-LocalCiSecret -Name 'RELEASE_SIGNING_PUBLIC_KEY' -Required }
    $signingKey = Get-LocalCiSecret -Name 'RELEASE_SIGNING_KEY' -Required
    $signingPassword = Get-LocalCiSecret -Name 'RELEASE_SIGNING_PASSWORD' -Required
    Invoke-LocalCiStep -Name 'Install Syft and cosign' -Yaml $yaml -Environment @{ GITHUB_ACTION_PATH = $actionPath } | Out-Null

    Invoke-LocalCiStep -Name 'Create and verify signed release evidence' -Yaml $yaml -Environment @{
        GITHUB_ACTION_PATH       = $actionPath
        RELEASE_DIR              = $releaseDir
        EVIDENCE_DIR             = $evidenceDir
        PRODUCT                  = $Product
        VERSION                  = $Version
        TAG                      = $Tag
        SBOM_ARCHIVES            = $SbomArchives
        PUBLIC_KEY               = $publicKeyPem
        RELEASE_SIGNING_KEY      = $signingKey
        RELEASE_SIGNING_PASSWORD = $signingPassword
    } | Out-Null

    $dryRun = {
        Write-Host "GitHub Release $Tag in $env:GITHUB_REPOSITORY (created if missing, latest: $MakeLatest, prerelease: $Prerelease)"
        Get-ChildItem -LiteralPath $evidenceDir -File | ForEach-Object { Write-Host "  attach $($_.Name)" }
        $ReleaseAssets -split "`r?`n" | Where-Object { $_ } | ForEach-Object { Write-Host "  attach $_" }
    }
    Invoke-LocalCiStep -Name 'Attach evidence to the GitHub Release' -Yaml $yaml -RequiresPublish -DryRun $dryRun -Environment @{
        GITHUB_ACTION_PATH = $actionPath
        GH_TOKEN           = $Token
        GH_REPO            = $env:GITHUB_REPOSITORY
        TAG                = $Tag
        RELEASE_DIR        = $releaseDir
        EVIDENCE_DIR       = $evidenceDir
        RELEASE_ASSETS     = $ReleaseAssets
        MAKE_LATEST        = $MakeLatest
        VERSION            = $Version
        PRERELEASE         = $Prerelease
    } | Out-Null
}
