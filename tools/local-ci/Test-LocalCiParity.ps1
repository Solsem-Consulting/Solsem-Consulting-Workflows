# Checks that every workflow and composite action has a local version in tools/local-ci and that
# they match: every .github/workflows/<name>.yml has tools/local-ci/<name>.ps1, every
# .github/actions/<name>/action.yml has tools/local-ci/actions/<name>.ps1, each input is a script
# parameter (release_tag / release-tag -> -ReleaseTag), and the script runs exactly the YAML's step
# names through Invoke-LocalCiStep -Name '<step name>'. A script without its workflow or action fails too;
# helpers go in tools/local-ci/lib/. Product repositories run it with -RepositoryRoot.
[CmdletBinding()]
param(
    [string]$RepositoryRoot = (Join-Path $PSScriptRoot '..' '..')
)

$ErrorActionPreference = 'Stop'
$root = [IO.Path]::GetFullPath($RepositoryRoot)
$localCi = Join-Path $root 'tools' 'local-ci'
$allowedExtraParameters = @('RepositoryRoot', 'Publish')
$errors = [Collections.Generic.List[string]]::new()

function ConvertTo-ParameterName([string]$InputName) {
    return -join ($InputName -split '[_-]' | Where-Object { $_ } | ForEach-Object { $_.Substring(0, 1).ToUpperInvariant() + $_.Substring(1) })
}

function Get-YamlContract([string]$Path) {
    $lines = @(Get-Content -LiteralPath $Path -Encoding utf8)
    $inputs = [Collections.Generic.List[string]]::new()
    $steps = [Collections.Generic.List[string]]::new()
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match '^(?<indent>\s*)inputs:\s*$') {
            $parentIndent = $Matches.indent.Length
            $childIndent = $null
            for ($j = $i + 1; $j -lt $lines.Count; $j++) {
                $line = $lines[$j]
                if (-not $line.Trim() -or $line.TrimStart().StartsWith('#')) { continue }
                $indent = $line.Length - $line.TrimStart().Length
                if ($indent -le $parentIndent) { break }
                if ($null -eq $childIndent) { $childIndent = $indent }
                if ($indent -eq $childIndent -and $line -match '^\s*(?<name>[A-Za-z0-9_-]+):') { $inputs.Add($Matches.name) }
            }
        }
        elseif ($lines[$i] -match '^\s*-\s+name:\s*(?<name>.+?)\s*$') {
            $steps.Add($Matches.name.Trim('"', "'"))
        }
    }
    return [pscustomobject]@{ Inputs = @($inputs | Select-Object -Unique); Steps = @($steps) }
}

function Get-ScriptContract([string]$Path) {
    $tokens = $null
    $parseErrors = $null
    $ast = [Management.Automation.Language.Parser]::ParseFile($Path, [ref]$tokens, [ref]$parseErrors)
    if ($parseErrors) { throw "Parse error in ${Path}: $($parseErrors[0].Message)" }
    $parameters = @($ast.ParamBlock.Parameters | ForEach-Object { $_.Name.VariablePath.UserPath })
    $steps = @($ast.FindAll({
                param($node)
                $node -is [Management.Automation.Language.CommandAst] -and $node.GetCommandName() -eq 'Invoke-LocalCiStep'
            }, $true) | ForEach-Object {
            $elements = $_.CommandElements
            for ($k = 1; $k -lt $elements.Count - 1; $k++) {
                if ($elements[$k] -is [Management.Automation.Language.CommandParameterAst] -and $elements[$k].ParameterName -eq 'Name') {
                    $value = $elements[$k + 1]
                    if ($value -isnot [Management.Automation.Language.StringConstantExpressionAst]) {
                        throw "${Path}:$($value.Extent.StartLineNumber): Invoke-LocalCiStep -Name must be a literal string."
                    }
                    $value.Value
                }
            }
        })
    return [pscustomobject]@{ Parameters = $parameters; Steps = $steps }
}

function Compare-Contract([string]$Yaml, [string]$Script) {
    $relativeYaml = [IO.Path]::GetRelativePath($root, $Yaml)
    $relativeScript = [IO.Path]::GetRelativePath($root, $Script)
    if (-not (Test-Path -LiteralPath $Script -PathType Leaf)) {
        $errors.Add("${relativeYaml}: no local version at $relativeScript")
        return
    }
    $yamlContract = Get-YamlContract $Yaml
    $scriptContract = Get-ScriptContract $Script

    $expectedParameters = @($yamlContract.Inputs | ForEach-Object { ConvertTo-ParameterName $_ })
    foreach ($parameter in $expectedParameters) {
        if ($parameter -notin $scriptContract.Parameters) { $errors.Add("${relativeScript}: missing parameter -$parameter for an input of $relativeYaml") }
    }
    foreach ($parameter in $scriptContract.Parameters) {
        if ($parameter -notin $expectedParameters -and $parameter -notin $allowedExtraParameters) {
            $errors.Add("${relativeScript}: parameter -$parameter is not an input of $relativeYaml")
        }
    }
    foreach ($step in $yamlContract.Steps) {
        if ($step -cnotin $scriptContract.Steps) { $errors.Add("${relativeScript}: missing step '$step' from $relativeYaml") }
    }
    foreach ($step in ($scriptContract.Steps | Select-Object -Unique)) {
        if ($step -cnotin $yamlContract.Steps) { $errors.Add("${relativeScript}: step '$step' is not in $relativeYaml") }
    }
}

$workflows = @(Get-ChildItem -Path (Join-Path $root '.github' 'workflows') -File -ErrorAction Ignore | Where-Object Extension -in '.yml', '.yaml')
foreach ($workflow in $workflows) {
    Compare-Contract $workflow.FullName (Join-Path $localCi "$($workflow.BaseName).ps1")
}

$actions = @(Get-ChildItem -Path (Join-Path $root '.github' 'actions') -Directory -ErrorAction Ignore |
        Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'action.yml') })
foreach ($action in $actions) {
    Compare-Contract (Join-Path $action.FullName 'action.yml') (Join-Path $localCi 'actions' "$($action.Name).ps1")
}
foreach ($script in @(Get-ChildItem -Path $localCi -Filter '*.ps1' -File -ErrorAction Ignore)) {
    if ($script.Name -ne 'Test-LocalCiParity.ps1' -and $script.BaseName -notin $workflows.BaseName) {
        $errors.Add("tools/local-ci/$($script.Name): no .github/workflows/$($script.BaseName).yml")
    }
}
foreach ($script in @(Get-ChildItem -Path (Join-Path $localCi 'actions') -Filter '*.ps1' -File -ErrorAction Ignore)) {
    if ($script.BaseName -notin $actions.Name) { $errors.Add("tools/local-ci/actions/$($script.Name): no .github/actions/$($script.BaseName)/action.yml") }
}

if ($errors.Count -gt 0) {
    $errors | ForEach-Object { Write-Host "::error::$_" }
    throw "Local CI parity failed with $($errors.Count) error(s)."
}
Write-Host "Local CI parity passed for $($workflows.Count) workflow(s) and $($actions.Count) action(s)."
