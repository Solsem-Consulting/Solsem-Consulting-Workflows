# Local version of .github/actions/candidate-manifest. Runs the action's own step from action.yml.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Path,
    [string]$ExpectedManifest = '',
    [string]$ExpectedDigest = '',
    [string]$RepositoryRoot = (Get-Location).Path,
    [switch]$Publish
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot '..' 'LocalCi.psm1')
$actionPath = Join-Path $PSScriptRoot '..' '..' '..' '.github' 'actions' 'candidate-manifest'
$candidatePath = [IO.Path]::GetFullPath($Path)

Invoke-LocalCiRun -Name 'candidate-manifest' -RepositoryRoot $RepositoryRoot -Publish:$Publish {
    $outputs = Invoke-LocalCiStep -Name 'Hash and verify release candidate' -Environment @{
        GITHUB_ACTION_PATH = $actionPath
        CANDIDATE_PATH     = $candidatePath
        EXPECTED_MANIFEST  = $ExpectedManifest
        EXPECTED_DIGEST    = $ExpectedDigest
    } -Yaml (Join-Path $actionPath 'action.yml')
    [pscustomobject]@{ manifest = $outputs['manifest']; digest = $outputs['digest']; 'file-count' = $outputs['file-count'] }
}
