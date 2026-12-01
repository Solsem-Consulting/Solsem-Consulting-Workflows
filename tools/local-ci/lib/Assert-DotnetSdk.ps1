# Local stand-in for actions/setup-dotnet: fails unless an installed .NET SDK matches -Version
# (for example 10.0.x or 10.0.100). It does not install anything.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Version)

$ErrorActionPreference = 'Stop'
$pattern = '^' + [regex]::Escape($Version).Replace('x', '\d+') + '(?:[-+ ]|$)'
$sdks = @(dotnet --list-sdks 2>$null)
if ($LASTEXITCODE -ne 0) { throw 'dotnet not found; install the .NET SDK.' }
$match = $sdks | Where-Object { $_ -match $pattern } | Select-Object -First 1
if (-not $match) { throw ".NET SDK $Version not installed. Installed: $(($sdks | ForEach-Object { $_.Split(' ')[0] }) -join ', ')" }
Write-Host ".NET SDK $Version found: $($match.Split(' ')[0])"
