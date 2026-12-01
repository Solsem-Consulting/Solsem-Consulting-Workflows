# Local version of .github/workflows/SC-Build.yml. Run it from the product repository root, or pass
# -RepositoryRoot. NUGET_AUTH_TOKEN comes from Get-LocalCiSecret (NUGET_AUTH_TOKEN, then
# GH_PACKAGES_READ_TOKEN, then `gh auth token`). -TimeoutMinutes is not enforced locally.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$BuildTarget,
    [string]$TestProjects = '',
    [string]$TestRunner = 'vstest',
    [string]$NugetConfig = '',
    [string]$DotnetVersion = '10.0.x',
    [int]$TimeoutMinutes = 60,
    [string]$RepositoryRoot = (Get-Location).Path,
    [switch]$Publish
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'LocalCi.psm1')
$yaml = Join-Path $PSScriptRoot '..' '..' '.github' 'workflows' 'SC-Build.yml'
$token = Get-LocalCiSecret -Name 'NUGET_AUTH_TOKEN'
if (-not $token) { $token = Get-LocalCiSecret -Name 'GH_PACKAGES_READ_TOKEN' }
if (-not $token) {
    # github.token locally: the gh login's token. Never printed.
    $token = gh auth token 2>$null
    $global:LASTEXITCODE = 0
}

Invoke-LocalCiRun -Name 'SC-Build' -RepositoryRoot $RepositoryRoot -Publish:$Publish -Environment @{
    NUGET_AUTH_TOKEN = $token
    BUILD_TARGET     = $BuildTarget
    NUGET_CONFIG     = $NugetConfig
    TEST_PROJECTS    = $TestProjects
    TEST_RUNNER      = $TestRunner
} {
    Invoke-LocalCiStep -Name 'Checkout' { Write-Host 'Local run: uses the working tree as it is.' } | Out-Null
    Invoke-LocalCiStep -Name 'Setup .NET' {
        & (Join-Path $PSScriptRoot 'lib' 'Assert-DotnetSdk.ps1') -Version $DotnetVersion
    } | Out-Null
    Invoke-LocalCiStep -Name 'Restore' -Yaml $yaml | Out-Null
    Invoke-LocalCiStep -Name 'Build' -Yaml $yaml | Out-Null
    Invoke-LocalCiStep -Name 'Run configured tests' -Yaml $yaml -If ($TestProjects -ne '') | Out-Null
    Invoke-LocalCiStep -Name 'Write test summary' -Yaml $yaml -If ($TestProjects -ne '') | Out-Null
}
