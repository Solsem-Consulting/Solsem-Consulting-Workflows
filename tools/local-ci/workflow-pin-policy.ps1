# Local version of .github/workflows/workflow-pin-policy.yml.
[CmdletBinding()]
param(
    [string]$RepositoryRoot = (Join-Path $PSScriptRoot '..' '..'),
    [switch]$Publish
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'LocalCi.psm1')
$yaml = Join-Path $PSScriptRoot '..' '..' '.github' 'workflows' 'workflow-pin-policy.yml'

Invoke-LocalCiRun -Name 'workflow-pin-policy' -RepositoryRoot $RepositoryRoot -Publish:$Publish {
    Invoke-LocalCiStep -Name 'Checkout' { Write-Host 'Local run: uses the working tree as it is.' } | Out-Null
    Invoke-LocalCiStep -Name 'Reject mutable workflow references' -Yaml $yaml | Out-Null
}
