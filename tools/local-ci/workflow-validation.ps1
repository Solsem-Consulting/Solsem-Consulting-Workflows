# Local version of .github/workflows/workflow-validation.yml.
[CmdletBinding()]
param(
    [string]$RepositoryRoot = (Join-Path $PSScriptRoot '..' '..'),
    [switch]$Publish
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'LocalCi.psm1')
$yaml = Join-Path $PSScriptRoot '..' '..' '.github' 'workflows' 'workflow-validation.yml'

Invoke-LocalCiRun -Name 'workflow-validation' -RepositoryRoot $RepositoryRoot -Publish:$Publish {
    Invoke-LocalCiStep -Name 'Checkout' { Write-Host 'Local run: uses the working tree as it is.' } | Out-Null
    Invoke-LocalCiStep -Name 'Validate workflows and regression fixtures' {
        & (Join-Path $PSScriptRoot 'actions' 'validate-workflows.ps1') -RunFixtures 'true'
    } | Out-Null
    Invoke-LocalCiStep -Name 'Test shared release actions' -Yaml $yaml | Out-Null
    Invoke-LocalCiStep -Name 'Test local CI module and parity' -Yaml $yaml | Out-Null
}
