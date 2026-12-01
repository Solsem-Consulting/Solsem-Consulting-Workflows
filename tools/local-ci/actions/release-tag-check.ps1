# Local version of .github/actions/release-tag-check. Runs the action's own bash step from
# action.yml; it reads tags through the GitHub API with `gh` (its own login, or -Token).
[CmdletBinding()]
param(
    [string]$Tag = '',
    [string]$TagPattern = 'v*',
    [string]$Token = '',
    [string]$RepositoryRoot = (Get-Location).Path,
    [switch]$Publish
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot '..' 'LocalCi.psm1')
$actionPath = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..' '..' '..' '.github' 'actions' 'release-tag-check'))

Invoke-LocalCiRun -Name 'release-tag-check' -RepositoryRoot $RepositoryRoot -Publish:$Publish {
    # github.event.repository.default_branch: read from the API, as the event payload does not exist locally.
    $defaultBranch = gh api "repos/$env:GITHUB_REPOSITORY" --jq .default_branch 2>$null
    $global:LASTEXITCODE = 0
    $outputs = Invoke-LocalCiStep -Name 'Require release tag on default branch' -Yaml (Join-Path $actionPath 'action.yml') -Environment @{
        GITHUB_ACTION_PATH = $actionPath
        GH_TOKEN           = $Token
        REPOSITORY         = $env:GITHUB_REPOSITORY
        DEFAULT_BRANCH     = $defaultBranch
        INPUT_TAG          = $Tag
        TAG_PATTERN        = $TagPattern
        REF_TYPE           = $env:GITHUB_REF_TYPE
        REF_NAME           = $env:GITHUB_REF_NAME
        SHA                = $env:GITHUB_SHA
    }
    [pscustomobject]@{ tag = $outputs['tag'] }
}
