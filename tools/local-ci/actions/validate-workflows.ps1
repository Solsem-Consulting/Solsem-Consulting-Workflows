# Local version of .github/actions/validate-workflows; runs the action's own steps. Validates the workflows of -RepositoryRoot
# against the shared contracts in this checkout. Needs Node.js/npm and ShellCheck on PATH. actionlint
# is downloaded and checksum-verified on Linux x64 (the only checksum the action pins); on other
# platforms an actionlint already on PATH is used.
[CmdletBinding()]
param(
    [string]$Product = 'none',
    [string]$RunFixtures = 'false',
    [string]$RepositoryRoot = (Get-Location).Path,
    [switch]$Publish
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot '..' 'LocalCi.psm1')
$actionPath = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..' '..' '..' '.github' 'actions' 'validate-workflows'))

Invoke-LocalCiRun -Name 'validate-workflows' -RepositoryRoot $RepositoryRoot -Publish:$Publish {
    $yaml = Join-Path $actionPath 'action.yml'
    $actionEnvironment = @{ GITHUB_ACTION_PATH = $actionPath }
    Invoke-LocalCiStep -Name 'Install validator dependencies' -Yaml $yaml -Environment $actionEnvironment | Out-Null

    $actionlintEnvironment = $actionEnvironment + @{
        ACTIONLINT_VERSION = '1.7.12'
        ACTIONLINT_SHA256  = '8aca8db96f1b94770f1b0d72b6dddcb1ebb8123cb3712530b08cc387b349a3d8'
    }
    if ($IsLinux -and [Runtime.InteropServices.RuntimeInformation]::OSArchitecture -eq 'X64') {
        Invoke-LocalCiStep -Name 'Install verified actionlint' -Yaml $yaml -Environment $actionlintEnvironment | Out-Null
    }
    else {
        Invoke-LocalCiStep -Name 'Install verified actionlint' -Environment $actionlintEnvironment {
            $installed = Get-Command -Name actionlint -CommandType Application -ErrorAction Ignore | Select-Object -First 1
            if (-not $installed) { throw 'No pinned actionlint checksum for this platform; install actionlint on PATH.' }
            Write-Warning "Using actionlint from PATH ($($installed.Source)); the action pins $env:ACTIONLINT_VERSION for Linux x64 only."
            Copy-Item -LiteralPath $installed.Source -Destination (Join-Path $env:RUNNER_TEMP 'actionlint')
        } | Out-Null
    }

    Invoke-LocalCiStep -Name 'Run actionlint and ShellCheck' -Yaml $yaml -Environment $actionEnvironment | Out-Null
    Invoke-LocalCiStep -Name 'Validate contracts and embedded shells' -Yaml $yaml -Environment ($actionEnvironment + @{ PRODUCT = $Product }) | Out-Null
    Invoke-LocalCiStep -Name 'Run regression fixtures' -Yaml $yaml -If ($RunFixtures -eq 'true') -Environment $actionEnvironment | Out-Null
}
