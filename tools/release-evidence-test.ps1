# Runs .github/actions/release-evidence/test/release-evidence.test.sh alone, for the Windows PC queue
# (which allows `pwsh -File tools/<name>.ps1`, not bash). Uses Git Bash on Windows, never the WSL bash.exe
# in System32. Prints the platform tools found and the test's ok/FAIL lines with user and temp paths
# replaced by <home>, <temp> and <repo>, so the queue's report is not withheld. Exit code: the test's.
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$test = Join-Path $root '.github' 'actions' 'release-evidence' 'test' 'release-evidence.test.sh'

function Hide-Path([string]$Line) {
    $pairs = [ordered]@{}
    foreach ($entry in @(@($root, '<repo>'), @([IO.Path]::GetTempPath(), '<temp>'), @($env:TEMP, '<temp>'), @($env:TMP, '<temp>'),
            @($env:USERPROFILE, '<home>'), @($env:HOME, '<home>'))) {
        $path = "$($entry[0])".TrimEnd('\', '/')
        if ($path.Length -lt 4) { continue }
        $pairs[$path] = $entry[1]
        $pairs[$path.Replace('\', '/')] = $entry[1]
        if ($path -match '^([A-Za-z]):\\(.*)$') { $pairs["/$($Matches[1].ToLower())/$($Matches[2].Replace('\', '/'))"] = $entry[1] }
    }
    foreach ($path in $pairs.Keys | Sort-Object Length -Descending) {
        $Line = $Line.Replace($path, $pairs[$path], [StringComparison]::OrdinalIgnoreCase)
    }
    # Anything left under a user profile, in Windows or Git Bash form.
    $Line = $Line -replace '(?i)[A-Z]:[\\/]Users[\\/][^\\/\s"'']+', '<home>'
    return ($Line -replace '(?i)/[a-z]/Users/[^/\s"'']+', '<home>')
}

$bash = if ($IsWindows) {
    @("$env:ProgramFiles\Git\bin\bash.exe", "${env:ProgramFiles(x86)}\Git\bin\bash.exe") |
        Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -First 1
}
else { (Get-Command -Name bash -CommandType Application -ErrorAction Ignore | Select-Object -First 1).Source }
if (-not $bash) {
    Write-Host 'FAIL Git Bash not found (Program Files\Git\bin\bash.exe)'
    exit 1
}

$probe = 'echo "platform $(uname -s)"; for t in jq perl sha256sum curl zip unzip pwsh cygpath; do ' +
    'if command -v "$t" > /dev/null 2>&1; then echo "tool $t: found"; else echo "tool $t: missing"; fi; done; ' +
    'if command -v cygpath > /dev/null 2>&1; then t="$(cygpath -u "$(cygpath -W)")/System32/tar.exe"; ' +
    'if [ -x "$t" ]; then echo "tool System32 tar.exe: found"; else echo "tool System32 tar.exe: missing"; fi; fi'
& $bash --noprofile --norc -c $probe 2>&1 | ForEach-Object { Write-Host (Hide-Path "$_") }

& $bash --noprofile --norc $test 2>&1 | ForEach-Object { Write-Host (Hide-Path "$_") }
$code = $LASTEXITCODE
Write-Host "release-evidence.test.sh exit $code"
exit $code
