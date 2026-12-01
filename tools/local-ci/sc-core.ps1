# Local version of .github/workflows/sc-core.yml. Run it from the product repository root, or pass
# -RepositoryRoot. The default-branch check reads the GitHub API with `gh`.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Solution,
    [bool]$RequireDefaultBranch = $false,
    [string]$Tag = '',
    [string]$RepositoryRoot = (Get-Location).Path,
    [switch]$Publish
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'LocalCi.psm1')
$yaml = Join-Path $PSScriptRoot '..' '..' '.github' 'workflows' 'sc-core.yml'

Invoke-LocalCiRun -Name 'sc-core' -RepositoryRoot $RepositoryRoot -Publish:$Publish {
    Invoke-LocalCiStep -Name 'Checkout' { Write-Host 'Local run: uses the working tree as it is.' } | Out-Null
    Invoke-LocalCiStep -Name 'Validate repository contract' -Yaml $yaml -Environment @{ SOLUTION = $Solution } | Out-Null

    # github.event.repository.default_branch: read from the API, as the event payload does not exist locally.
    $defaultBranch = if ($RequireDefaultBranch) { gh api "repos/$env:GITHUB_REPOSITORY" --jq .default_branch 2>$null } else { '' }
    $global:LASTEXITCODE = 0
    Invoke-LocalCiStep -Name 'Require release commit on default branch' -Yaml $yaml -If $RequireDefaultBranch -Environment @{
        REPOSITORY     = $env:GITHUB_REPOSITORY
        DEFAULT_BRANCH = $defaultBranch
        INPUT_TAG      = $Tag
        REF_TYPE       = $env:GITHUB_REF_TYPE
        REF_NAME       = $env:GITHUB_REF_NAME
    } | Out-Null

    Invoke-LocalCiStep -Name 'Write preflight summary' -Yaml $yaml -Environment @{ SOLUTION = $Solution } | Out-Null
}
