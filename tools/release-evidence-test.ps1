# Runs .github/actions/release-evidence/test/release-evidence.test.sh alone, for the Windows PC queue
# (which allows `pwsh -File tools/<name>.ps1`, not bash). Uses Git Bash on Windows, never the WSL bash.exe
# in System32. Prints the platform tools found and the test's ok/FAIL lines.
#
# The queue withholds a report that contains a user path (`C:\Users\…`, any slash, any case), so every
# line this script prints, its own errors included, goes through Hide-Path: known roots become <repo>,
# <temp> and <home>, and any other absolute path keeps only its file name (<path>/name).
# Exit code: the test's, or 1 when the wrapper itself fails.
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))

function Hide-Path([string]$Line) {
    $pairs = [ordered]@{}
    foreach ($entry in @(@($root, '<repo>'), @([IO.Path]::GetTempPath(), '<temp>'), @($env:TEMP, '<temp>'), @($env:TMP, '<temp>'),
            @($env:USERPROFILE, '<home>'), @($env:HOME, '<home>'))) {
        $path = "$($entry[0])".TrimEnd('\', '/')
        if ($path.Length -lt 4) { continue }
        $pairs[$path] = $entry[1]
        $pairs[$path.Replace('\', '/')] = $entry[1]
        $pairs[$path.Replace('\', '\\')] = $entry[1]
        if ($path -match '^([A-Za-z]):\\(.*)$') { $pairs["/$($Matches[1].ToLower())/$($Matches[2].Replace('\', '/'))"] = $entry[1] }
    }
    foreach ($path in @($pairs.Keys | Sort-Object Length -Descending)) {
        $Line = $Line.Replace([string]$path, [string]$pairs[$path], [StringComparison]::OrdinalIgnoreCase)
    }
    # Any other absolute path: Windows (C:\…, C:/…, C:\\…) and Git Bash (/c/…) forms keep their file name only.
    $Line = $Line -replace '(?i)\b[a-z]:[\\/]+(?:[^\s"''<>|]*[\\/])?([^\s"''<>|\\/]*)', '<path>/$1'
    return ($Line -replace '(?i)(?<![\w<>.])/[a-z]/(?:[^\s"''<>|]*/)?([^\s"''<>|/]*)', '<path>/$1')
}

function Out-Line([string]$Line) { Write-Host (Hide-Path $Line) }

try {
    Out-Line "wrapper start; pwsh $($PSVersionTable.PSVersion); windows $IsWindows"
    $bash = if ($IsWindows) {
        @("$env:ProgramFiles\Git\bin\bash.exe", "${env:ProgramFiles(x86)}\Git\bin\bash.exe") |
            Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -First 1
    }
    else { (Get-Command -Name bash -CommandType Application -ErrorAction Ignore | Select-Object -First 1).Source }
    if (-not $bash) {
        Out-Line 'FAIL Git Bash not found (Program Files\Git\bin\bash.exe)'
        exit 1
    }

    # Run from the repository root with a relative, forward-slash path, so the test finds the action
    # through BASH_SOURCE however the queue spells its work folder.
    Set-Location -LiteralPath $root
    $probe = 'echo "bash $BASH_VERSION, $(uname -s)"; for t in jq perl sha256sum curl zip unzip pwsh cygpath; do ' +
        'if command -v "$t" > /dev/null 2>&1; then echo "tool $t: found"; else echo "tool $t: missing"; fi; done; ' +
        'if command -v cygpath > /dev/null 2>&1; then t="$(cygpath -u "$(cygpath -W)")/System32/tar.exe"; ' +
        'if [ -x "$t" ]; then echo "tool System32 tar.exe: found"; else echo "tool System32 tar.exe: missing"; fi; fi'
    & $bash --noprofile --norc -c $probe 2>&1 | ForEach-Object { Out-Line "$_" }

    & $bash --noprofile --norc '.github/actions/release-evidence/test/release-evidence.test.sh' 2>&1 | ForEach-Object { Out-Line "$_" }
    $code = $LASTEXITCODE
    Out-Line "release-evidence.test.sh exit $code"
    exit $code
}
catch {
    Out-Line "FAIL wrapper error: $($_.Exception.Message)"
    Out-Line "     at line $($_.InvocationInfo.ScriptLineNumber): $($_.InvocationInfo.Line.Trim())"
    exit 1
}
