<#
.SYNOPSIS
Adds a local CI secret to the SecretManagement vault, or checks which local CI secrets are there.
.DESCRIPTION
Set mode stores "<Scope>.<Name>", the name Get-LocalCiSecret looks up. The value comes from -FromFile
(read whole, for multi-line values such as cosign.key) or from a hidden Read-Host -AsSecureString
prompt. The value is never a parameter, never printed and never part of a command line, so it does
not reach the PSReadLine history.

Check mode (-Check) lists, for each repository and name, whether "<repo>.<Name>" or "shared.<Name>"
exists, using Get-SecretInfo. It reads names only, never values (SecretStore may still ask for the
vault password to open the store).
.EXAMPLE
& ./tools/local-ci/lib/Set-LocalCiSecret.ps1 -Scope shared -Name RELEASE_SIGNING_KEY -FromFile C:\keys\cosign.key
.EXAMPLE
& ./tools/local-ci/lib/Set-LocalCiSecret.ps1 -Scope shared -Name RELEASE_SIGNING_PASSWORD
.EXAMPLE
& ./tools/local-ci/lib/Set-LocalCiSecret.ps1 -Check -Repository cvsmia, KaremoSuite
#>
[CmdletBinding(DefaultParameterSetName = 'Set')]
param(
    [Parameter(Mandatory, ParameterSetName = 'Set')]
    [ValidatePattern('^[A-Za-z0-9][A-Za-z0-9_-]*$')][string]$Scope,

    [Parameter(Mandatory, ParameterSetName = 'Set')]
    [ValidatePattern('^[A-Za-z_][A-Za-z0-9_]*$')][string]$Name,

    [Parameter(ParameterSetName = 'Set')][string]$FromFile,

    [Parameter(Mandatory, ParameterSetName = 'Check')][switch]$Check,

    [Parameter(Mandatory, ParameterSetName = 'Check')]
    [ValidatePattern('^[A-Za-z0-9][A-Za-z0-9_-]*$')][string[]]$Repository,

    [Parameter(ParameterSetName = 'Check')]
    [ValidatePattern('^[A-Za-z_][A-Za-z0-9_]*$')][string[]]$Names = @(
        'RELEASE_SIGNING_KEY', 'RELEASE_SIGNING_PASSWORD', 'RELEASE_SIGNING_PUBLIC_KEY', 'NUGET_AUTH_TOKEN', 'GH_PACKAGES_READ_TOKEN'
    ),

    [string]$Vault
)

$ErrorActionPreference = 'Stop'
foreach ($command in 'Get-SecretInfo', 'Set-Secret') {
    if (-not (Get-Command -Name $command -ErrorAction Ignore)) {
        throw "$command not found. Install Microsoft.PowerShell.SecretManagement and Microsoft.PowerShell.SecretStore, and register a vault (tools/local-ci/README.md, 'Secrets')."
    }
}
$vaultParameter = if ($Vault) { @{ Vault = $Vault } } else { @{} }

if ($Check) {
    $existing = @(Get-SecretInfo @vaultParameter | ForEach-Object Name)
    foreach ($repositoryName in $Repository) {
        foreach ($secretName in $Names) {
            $found = @("$repositoryName.$secretName", "shared.$secretName") | Where-Object { $_ -in $existing } | Select-Object -First 1
            [pscustomobject]@{ Repository = $repositoryName; Name = $secretName; Found = if ($found) { $found } else { 'missing' } }
        }
    }
    return
}

$secretName = "$Scope.$Name"
if ($FromFile) {
    $path = (Resolve-Path -LiteralPath $FromFile).ProviderPath
    $value = [IO.File]::ReadAllText($path)
    if ([string]::IsNullOrWhiteSpace($value)) { throw "File for $secretName is empty." }
    Set-Secret -Name $secretName -Secret $value @vaultParameter
    $value = $null
}
else {
    $secure = Read-Host -Prompt "Value for $secretName (hidden)" -AsSecureString
    if ($null -eq $secure -or $secure.Length -eq 0) { throw "No value entered for $secretName." }
    Set-Secret -Name $secretName -SecureStringSecret $secure @vaultParameter
    $secure.Dispose()
}
Write-Host "Stored $secretName."
