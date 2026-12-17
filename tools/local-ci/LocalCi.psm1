#Requires -Version 7.2
# LocalCi: run GitHub Actions workflows and composite actions locally, step by step.
# Public API (see tools/local-ci/README.md): Invoke-LocalCiRun, Invoke-LocalCiStep,
# Get-LocalCiSecret, Invoke-LocalCiBash, Get-LocalCiRun, Assert-LocalCiWorkflowsPin. Keep it this small: product
# repositories pin this module by commit SHA.

Set-StrictMode -Version 3.0

$script:Run = $null

function Set-LocalCiEnv {
    # Sets an environment variable and remembers the first original value so the run can restore it.
    param([Parameter(Mandatory)][string]$Name, [AllowNull()][AllowEmptyString()][string]$Value)

    if (-not $script:Run.SavedEnv.ContainsKey($Name)) {
        $script:Run.SavedEnv[$Name] = [Environment]::GetEnvironmentVariable($Name)
    }
    [Environment]::SetEnvironmentVariable($Name, $(if ([string]::IsNullOrEmpty($Value)) { $null } else { $Value }))
}

function Set-LocalCiDefaultEnv {
    # GITHUB_* emulation: a value already in the environment wins, so a caller can override any of them.
    param([Parameter(Mandatory)][string]$Name, [AllowEmptyString()][string]$Value)

    if ([string]::IsNullOrEmpty([Environment]::GetEnvironmentVariable($Name))) {
        Set-LocalCiEnv -Name $Name -Value $Value
    }
}

function Invoke-LocalCiGit {
    param([Parameter(Mandatory)][string]$Root, [Parameter(Mandatory)][string[]]$Arguments)

    $output = & git -C $Root @Arguments 2>$null
    if ($LASTEXITCODE -ne 0) { $global:LASTEXITCODE = 0; return $null }
    return [string]($output | Select-Object -First 1)
}

function Get-LocalCiRepositoryName {
    param([Parameter(Mandatory)][string]$Root)

    $url = Invoke-LocalCiGit $Root 'remote', 'get-url', 'origin'
    if ($url -and $url -match '[:/](?<owner>[^/:]+)/(?<name>[^/]+?)(?:\.git)?/?$') {
        return "$($Matches.owner)/$($Matches.name)"
    }
    return "local/$(Split-Path -Leaf $Root)"
}

function Read-LocalCiFileCommands {
    # Parses a GITHUB_OUTPUT / GITHUB_ENV file: "name=value" and "name<<DELIMITER" ... "DELIMITER".
    param([Parameter(Mandatory)][string]$Path)

    $values = [ordered]@{}
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return $values }
    $lines = @(Get-Content -LiteralPath $Path -Encoding utf8)
    for ($i = 0; $i -lt $lines.Count; $i++) {
        $line = $lines[$i]
        if ($line -match '^(?<name>[^=<]+)<<(?<delimiter>.+)$') {
            $body = [Collections.Generic.List[string]]::new()
            for ($i++; $i -lt $lines.Count -and $lines[$i] -ne $Matches.delimiter; $i++) { $body.Add($lines[$i]) }
            if ($i -ge $lines.Count) { throw "Unterminated multiline value '$($Matches.name)' in $Path." }
            $values[$Matches.name] = $body -join "`n"
        }
        elseif ($line -match '^(?<name>[^=]+)=(?<value>.*)$') {
            $values[$Matches.name] = $Matches.value
        }
        elseif ($line.Trim()) {
            throw "Invalid line in ${Path}: $line"
        }
    }
    return $values
}

function Write-LocalCiStepLog {
    param([string]$Name, [string]$Result, [double]$Seconds, [string]$Note = '')

    $entry = [pscustomobject]@{ Name = $Name; Result = $Result; Seconds = [math]::Round($Seconds, 1); Note = $Note }
    $script:Run.Steps.Add($entry)
    $line = "{0}`t{1}`t{2:0.0}s`t{3}" -f (Get-Date -Format 'yyyy-MM-ddTHH:mm:sszzz'), $Result, $entry.Seconds, $Name
    if ($Note) { $line += "`t$Note" }
    Add-Content -LiteralPath $script:Run.LogPath -Value $line -Encoding utf8
    $color = switch ($Result) { 'ok' { 'Green' } 'fail' { 'Red' } default { 'Yellow' } }
    Write-Host ("[local-ci] {0,-7} {1}{2}" -f $Result, $Name, $(if ($Note) { " ($Note)" } else { '' })) -ForegroundColor $color
}

function Get-LocalCiYamlStep {
    # Writes the `run:` block of step -Name in a workflow or action.yml to a script file, wrapped the
    # way the runner does for pwsh ($ErrorActionPreference = 'stop', exit with the last exit code), and
    # returns its shell and path. bash runs it with --noprofile --norc -eo pipefail, like the runner.
    param([Parameter(Mandatory)][string]$Path, [Parameter(Mandatory)][string]$Name, [Parameter(Mandatory)][string]$ScriptPath)

    $lines = @(Get-Content -LiteralPath $Path -Encoding utf8)
    $starts = @(for ($i = 0; $i -lt $lines.Count; $i++) {
            if ($lines[$i] -match '^(?<indent>\s*)-\s+name:\s*(?<name>.+?)\s*$' -and $Matches.name.Trim('"', "'") -ceq $Name) { $i }
        })
    if ($starts.Count -ne 1) { throw "Expected one step named '$Name' in ${Path}, found $($starts.Count)." }
    $stepIndent = $lines[$starts[0]].IndexOf('-') + 2
    $shell = $null
    $body = $null
    for ($i = $starts[0] + 1; $i -lt $lines.Count; $i++) {
        $line = $lines[$i]
        if ($line.Trim() -and ($line.Length - $line.TrimStart().Length) -lt $stepIndent) { break }
        if ($line -match "^\s{$stepIndent}shell:\s*(?<shell>\S+)\s*$") { $shell = $Matches.shell }
        elseif ($line -match "^\s{$stepIndent}run:\s*\|\s*$") {
            $block = [Collections.Generic.List[string]]::new()
            for ($i++; $i -lt $lines.Count -and (-not $lines[$i].Trim() -or ($lines[$i].Length - $lines[$i].TrimStart().Length) -gt $stepIndent); $i++) {
                $block.Add($lines[$i])
            }
            $i--
            $first = $block | Where-Object { $_.Trim() } | Select-Object -First 1
            $blockIndent = $first.Length - $first.TrimStart().Length
            $body = ($block | ForEach-Object { if ($_.Length -ge $blockIndent) { $_.Substring($blockIndent) } else { '' } }) -join "`n"
        }
        elseif ($line -match "^\s{$stepIndent}run:\s*(?<run>\S.*)$") {
            $body = $Matches.run.Trim()
            if ($body -match "^'(.*)'$") { $body = $Matches[1] -replace "''", "'" }
            elseif ($body -match '^"(.*)"$') { $body = $Matches[1] }
        }
    }
    if ($null -eq $body) { throw "Step '$Name' in $Path has no run: block." }
    if ($body.Contains('${{')) { throw "Step '$Name' in $Path uses `${{ }} in run:; move the value to env:." }

    switch ($shell) {
        'pwsh' {
            $file = "$ScriptPath.ps1"
            "`$ErrorActionPreference = 'stop'`n$body`nif ((Test-Path -LiteralPath variable:\LASTEXITCODE)) { exit `$LASTEXITCODE }`n" |
                Set-Content -LiteralPath $file -Encoding utf8
            return [pscustomobject]@{ Shell = 'pwsh'; File = $file }
        }
        'bash' {
            $file = "$ScriptPath.sh"
            [IO.File]::WriteAllText($file, "$body`n")
            return [pscustomobject]@{ Shell = 'bash'; File = $file }
        }
        default { throw "Step '$Name' in ${Path}: shell '$shell' is not supported locally (pwsh or bash)." }
    }
}

function Get-LocalCiRun {
    <#
    .SYNOPSIS
    Returns the active local CI run, or $null outside Invoke-LocalCiRun.
    .OUTPUTS
    PSCustomObject with Name, RepositoryRoot, Repository, Sha, Publish, Directory, LogPath, SummaryPath and Steps.
    #>
    [CmdletBinding()]
    param()

    return $script:Run
}

function Invoke-LocalCiRun {
    <#
    .SYNOPSIS
    Runs a local workflow or action: sets up GITHUB_* emulation, a run directory and a step log, runs
    the script block, prints a summary and restores the environment.
    .DESCRIPTION
    When a run is already active (an action script called from a workflow script), the script block
    runs inside that run: its steps are logged with "<Name>/" in front, and the outer -Publish applies.
    Returns the script block's output, so scripts can return their workflow or action outputs.
    .PARAMETER Name
    Workflow or action name, for example 'SC-Build' or 'release-tag-check'.
    .PARAMETER RepositoryRoot
    Repository to run against (the "checkout"); its git top level is used.
    .PARAMETER Publish
    Allow steps marked -RequiresPublish (GitHub Releases, approval). Without it they are skipped.
    .PARAMETER Environment
    Job-level environment variables, like `env:` on a job.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory, Position = 0)][scriptblock]$ScriptBlock,
        [string]$RepositoryRoot = (Get-Location).Path,
        [switch]$Publish,
        [hashtable]$Environment = @{}
    )

    if ($script:Run) {
        $previousPrefix = $script:Run.Prefix
        $script:Run.Prefix = "$previousPrefix$Name/"
        try { return & $ScriptBlock }
        finally { $script:Run.Prefix = $previousPrefix }
    }

    $root = Invoke-LocalCiGit $RepositoryRoot 'rev-parse', '--show-toplevel'
    if (-not $root) { throw "Not a git repository: $RepositoryRoot" }
    $root = [IO.Path]::GetFullPath($root)
    $repository = Get-LocalCiRepositoryName -Root $root
    $sha = Invoke-LocalCiGit $root 'rev-parse', 'HEAD'
    $runId = Get-Date -Format 'yyyyMMddHHmmss'
    # Output of the latest run: artifacts/local-ci/<name>/ in the repository (keep it in .gitignore).
    $base = if ($env:LOCAL_CI_ROOT) { $env:LOCAL_CI_ROOT } else { Join-Path $root 'artifacts' 'local-ci' }
    $directory = Join-Path $base $Name
    if (Test-Path -LiteralPath $directory) { Remove-Item -LiteralPath $directory -Recurse -Force }
    New-Item -ItemType Directory -Path (Join-Path $directory 'artifacts') -Force | Out-Null
    # RUNNER_TEMP is outside the repository and deleted when the run ends, also on failure.
    $temp = Join-Path ([IO.Path]::GetTempPath()) "local-ci-$([guid]::NewGuid().ToString('N'))"
    New-Item -ItemType Directory -Path $temp -Force | Out-Null

    $script:Run = [pscustomobject]@{
        Name           = $Name
        RepositoryRoot = $root
        Repository     = $repository
        Sha            = $sha
        Publish        = [bool]$Publish
        Directory      = $directory
        Temp           = $temp
        LogPath        = Join-Path $directory 'steps.log'
        SummaryPath    = Join-Path $directory 'summary.md'
        Steps          = [Collections.Generic.List[object]]::new()
        SavedEnv       = @{}
        Prefix         = ''
        StepCounter    = 0
    }
    New-Item -ItemType File -Path $script:Run.LogPath, $script:Run.SummaryPath -Force | Out-Null

    $failed = $true
    try {
        $branch = Invoke-LocalCiGit $root 'symbolic-ref', '--quiet', '--short', 'HEAD'
        $tag = if ($branch) { $null } else { Invoke-LocalCiGit $root 'describe', '--tags', '--exact-match', 'HEAD' }
        $ref, $refName, $refType = if ($branch) { "refs/heads/$branch", $branch, 'branch' }
        elseif ($tag) { "refs/tags/$tag", $tag, 'tag' }
        else { $sha, $sha, 'commit' }

        $os = if ($IsWindows) { 'Windows' } elseif ($IsMacOS) { 'macOS' } else { 'Linux' }
        $defaults = [ordered]@{
            LOCAL_CI                = 'true'
            GITHUB_WORKSPACE        = $root
            GITHUB_REPOSITORY       = $repository
            GITHUB_REPOSITORY_OWNER = $repository.Split('/')[0]
            GITHUB_SHA              = $sha
            GITHUB_REF              = $ref
            GITHUB_REF_NAME         = $refName
            GITHUB_REF_TYPE         = $refType
            GITHUB_EVENT_NAME       = 'workflow_dispatch'
            GITHUB_ACTOR            = [Environment]::UserName
            GITHUB_RUN_ID           = $runId
            GITHUB_RUN_NUMBER       = '1'
            GITHUB_RUN_ATTEMPT      = '1'
            GITHUB_SERVER_URL       = 'https://github.com'
            GITHUB_API_URL          = 'https://api.github.com'
            GITHUB_WORKFLOW         = $Name
            GITHUB_WORKFLOW_REF     = "$repository/tools/local-ci@$ref"
            RUNNER_OS               = $os
            RUNNER_ARCH             = [Runtime.InteropServices.RuntimeInformation]::OSArchitecture.ToString().ToUpperInvariant()
            RUNNER_TEMP             = $temp
        }
        foreach ($key in $defaults.Keys) { Set-LocalCiDefaultEnv -Name $key -Value $defaults[$key] }
        Set-LocalCiEnv -Name 'GITHUB_STEP_SUMMARY' -Value $script:Run.SummaryPath
        foreach ($key in $Environment.Keys) { Set-LocalCiEnv -Name $key -Value ([string]$Environment[$key]) }

        Write-Host "[local-ci] $Name on $repository@$sha ($env:GITHUB_REF), publish: $([bool]$Publish)"
        Push-Location -LiteralPath $root
        try { & $ScriptBlock }
        finally { Pop-Location }
        $failed = $false
    }
    finally {
        $result = if ($failed) { 'failed' } else { 'passed' }
        $counts = $script:Run.Steps | Group-Object Result | ForEach-Object { "$($_.Count) $($_.Name)" }
        Add-Content -LiteralPath $script:Run.LogPath -Value "# $Name $result at $sha; steps: $($counts -join ', ')" -Encoding utf8
        Write-Host "[local-ci] $Name $result at $sha; steps: $($counts -join ', ')"
        Write-Host "[local-ci] log: $($script:Run.LogPath)"
        Write-Host "[local-ci] summary: $($script:Run.SummaryPath)"
        foreach ($key in $script:Run.SavedEnv.Keys) { [Environment]::SetEnvironmentVariable($key, $script:Run.SavedEnv[$key]) }
        Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction Ignore
        $script:Run = $null
    }
}

function Invoke-LocalCiStep {
    <#
    .SYNOPSIS
    Runs one step of a workflow or action and logs it. Mirrors a `shell: pwsh` step.
    .DESCRIPTION
    The step fails when the script block throws or leaves a non-zero $LASTEXITCODE. Each step gets
    fresh GITHUB_OUTPUT, GITHUB_ENV and GITHUB_PATH files; GITHUB_ENV and GITHUB_PATH apply to later
    steps. Returns the step outputs as an ordered hashtable (empty when the step is skipped).
    .PARAMETER Name
    The step name exactly as in the YAML; Test-LocalCiParity.ps1 compares them.
    .PARAMETER ScriptBlock
    Local code for the step, for `uses:` steps that have no `run:` block.
    .PARAMETER Yaml
    Workflow or action.yml file: run the `run:` block of the step called -Name from that file, with its
    `shell` (pwsh or bash), so the local run executes the same code as the workflow. The block must not
    contain `${{ }}` expressions; pass their values through -Environment instead.
    .PARAMETER If
    Like `if:`. When false the step is logged as skipped.
    .PARAMETER RequiresPublish
    The step has effects outside this machine (GitHub Release, approval). Skipped without -Publish.
    .PARAMETER DryRun
    With -RequiresPublish and no -Publish: runs instead of the step, to show what would be sent.
    .PARAMETER Environment
    Step environment variables, like `env:` on a step. Restored after the step.
    #>
    [CmdletBinding(DefaultParameterSetName = 'ScriptBlock')]
    param(
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory, Position = 0, ParameterSetName = 'ScriptBlock')][scriptblock]$ScriptBlock,
        [Parameter(Mandatory, ParameterSetName = 'Yaml')][string]$Yaml,
        [bool]$If = $true,
        [switch]$RequiresPublish,
        [scriptblock]$DryRun,
        [hashtable]$Environment = @{},
        [string]$WorkingDirectory
    )

    if (-not $script:Run) { throw 'Invoke-LocalCiStep must run inside Invoke-LocalCiRun.' }
    $fullName = "$($script:Run.Prefix)$Name"
    if (-not $If) {
        Write-LocalCiStepLog -Name $fullName -Result 'skipped' -Seconds 0 -Note 'condition false'
        return [ordered]@{}
    }
    if ($RequiresPublish -and -not $script:Run.Publish) {
        if ($DryRun) {
            Write-Host "[local-ci] >>> $fullName (dry run, would send:)"
            & $DryRun | Out-Host
        }
        Write-LocalCiStepLog -Name $fullName -Result 'skipped' -Seconds 0 -Note 'needs -Publish'
        return [ordered]@{}
    }

    $stepId = ++$script:Run.StepCounter
    if ($PSCmdlet.ParameterSetName -eq 'Yaml') {
        $yamlStep = Get-LocalCiYamlStep -Path $Yaml -Name $Name -ScriptPath (Join-Path $script:Run.Directory "step$stepId")
    }
    $files = @{}
    foreach ($kind in 'OUTPUT', 'ENV', 'PATH') {
        $files[$kind] = Join-Path $script:Run.Directory "step$stepId.$($kind.ToLowerInvariant())"
        New-Item -ItemType File -Path $files[$kind] -Force | Out-Null
    }

    $saved = @{}
    $stepEnvironment = @{ GITHUB_OUTPUT = $files.OUTPUT; GITHUB_ENV = $files.ENV; GITHUB_PATH = $files.PATH } + $Environment
    foreach ($key in $stepEnvironment.Keys) {
        $saved[$key] = [Environment]::GetEnvironmentVariable($key)
        $value = [string]$stepEnvironment[$key]
        [Environment]::SetEnvironmentVariable($key, $(if ($value) { $value } else { $null }))
    }

    Write-Host "[local-ci] >>> $fullName"
    $watch = [Diagnostics.Stopwatch]::StartNew()
    $global:LASTEXITCODE = 0
    $location = if ($WorkingDirectory) { $WorkingDirectory } else { $script:Run.RepositoryRoot }
    Push-Location -LiteralPath $location
    try {
        if ($PSCmdlet.ParameterSetName -eq 'Yaml') {
            if ($yamlStep.Shell -eq 'pwsh') { & ([Environment]::ProcessPath) -NoLogo -NoProfile -NonInteractive -File $yamlStep.File | Out-Host }
            else { Invoke-LocalCiBash -File $yamlStep.File | Out-Host }
        }
        else { & $ScriptBlock | Out-Host }
        if ($global:LASTEXITCODE -ne 0) { throw "Step '$fullName' exited with code $global:LASTEXITCODE." }
    }
    catch {
        Write-LocalCiStepLog -Name $fullName -Result 'fail' -Seconds $watch.Elapsed.TotalSeconds -Note $_.Exception.Message.Split("`n")[0]
        throw
    }
    finally {
        Pop-Location
        foreach ($key in $saved.Keys) { [Environment]::SetEnvironmentVariable($key, $saved[$key]) }
    }

    $outputs = Read-LocalCiFileCommands -Path $files.OUTPUT
    $newEnvironment = Read-LocalCiFileCommands -Path $files.ENV
    foreach ($key in $newEnvironment.Keys) { Set-LocalCiEnv -Name $key -Value $newEnvironment[$key] }
    foreach ($path in @(Get-Content -LiteralPath $files.PATH -Encoding utf8 | Where-Object { $_ })) {
        Set-LocalCiEnv -Name 'PATH' -Value ($path + [IO.Path]::PathSeparator + $env:PATH)
    }
    Write-LocalCiStepLog -Name $fullName -Result 'ok' -Seconds $watch.Elapsed.TotalSeconds
    return $outputs
}

function Get-LocalCiSecret {
    <#
    .SYNOPSIS
    Returns a secret by name, or $null when it is not set.
    .DESCRIPTION
    Lookup order: the environment variable <Name>; then SecretManagement secret "<repo>.<Name>", where
    <repo> is the repository name without owner (for example "cvsmia.NUGET_AUTH_TOKEN"); then
    "shared.<Name>". The value is never written to the console or the step log.
    .PARAMETER Required
    Throw, with where to set it, when the secret is not found. The message includes the last
    SecretManagement error (for example a vault that cannot be unlocked), never a value.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)][ValidatePattern('^[A-Za-z_][A-Za-z0-9_]*$')][string]$Name,
        [switch]$Required
    )

    $value = [Environment]::GetEnvironmentVariable($Name)
    if (-not [string]::IsNullOrEmpty($value)) { return $value }

    $repository = if ($script:Run) { $script:Run.Repository } elseif ($env:GITHUB_REPOSITORY) { $env:GITHUB_REPOSITORY } else { Get-LocalCiRepositoryName -Root (Get-Location).Path }
    $repositoryName = $repository.Split('/')[-1]
    $candidates = @("$repositoryName.$Name", "shared.$Name")
    $vaultError = $null
    if (Get-Command -Name 'Get-Secret' -ErrorAction Ignore) {
        foreach ($candidate in $candidates) {
            try {
                $secret = Get-Secret -Name $candidate -AsPlainText -ErrorAction Stop
                if (-not [string]::IsNullOrEmpty($secret)) { return [string]$secret }
            }
            catch {
                $vaultError = $_.Exception.Message
                Write-Verbose "Secret '$candidate' not available: $vaultError"
            }
        }
    }
    if ($Required) {
        $message = "Secret $Name not found. Set environment variable $Name, or SecretManagement secret '$($candidates[0])' or '$($candidates[1])'."
        if ($vaultError) { $message += " Last SecretManagement error: $vaultError See 'Secrets' in tools/local-ci/README.md." }
        throw $message
    }
    return $null
}

function Invoke-LocalCiBash {
    <#
    .SYNOPSIS
    Runs a bash script file or command, like `shell: bash`, and throws on a non-zero exit code.
    .DESCRIPTION
    On Windows it uses Git Bash (not the WSL bash.exe in System32), like GitHub's Windows runners.
    #>
    [CmdletBinding(DefaultParameterSetName = 'File')]
    param(
        [Parameter(Mandatory, ParameterSetName = 'File', Position = 0)][string]$File,
        [Parameter(Mandatory, ParameterSetName = 'Command')][string]$Command,
        [string[]]$Arguments = @()
    )

    $bash = if ($IsWindows) {
        @("$env:ProgramFiles\Git\bin\bash.exe", "${env:ProgramFiles(x86)}\Git\bin\bash.exe") |
            Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -First 1
    }
    else { (Get-Command -Name bash -CommandType Application -ErrorAction Ignore | Select-Object -First 1).Source }
    if (-not $bash) { throw 'bash not found; on Windows install Git for Windows (Git Bash).' }

    if ($PSCmdlet.ParameterSetName -eq 'File') { & $bash --noprofile --norc -eo pipefail $File @Arguments }
    else { & $bash --noprofile --norc -eo pipefail -c $Command 'bash' @Arguments }
    if ($LASTEXITCODE -ne 0) { throw "bash exited with code $LASTEXITCODE." }
}

function Assert-LocalCiWorkflowsPin {
    <#
    .SYNOPSIS
    For product repositories: finds the Solsem-Consulting-Workflows checkout and stops unless it is
    at the commit the product workflow pins. Returns the checkout path.
    .DESCRIPTION
    The checkout is $env:SOLSEM_WORKFLOWS_DIR, else ../Solsem-Consulting-Workflows next to the product
    repository. The pin is the SHA in `uses: Solsem-Consulting/Solsem-Consulting-Workflows/...@<sha>`
    lines of -Yaml; they must all name one SHA.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)][string]$Yaml,
        [string]$RepositoryRoot = (Get-Location).Path
    )

    $pins = @(Get-Content -LiteralPath $Yaml -Encoding utf8 | ForEach-Object {
            if ($_ -match '^\s*(?:-\s*)?uses:\s*Solsem-Consulting/Solsem-Consulting-Workflows/[^@\s]+@(?<sha>[0-9a-fA-F]{40})\b') { $Matches.sha.ToLowerInvariant() }
        } | Select-Object -Unique)
    if ($pins.Count -eq 0) { throw "$Yaml does not pin Solsem-Consulting-Workflows by commit SHA." }
    if ($pins.Count -gt 1) { throw "$Yaml pins Solsem-Consulting-Workflows at more than one SHA: $($pins -join ', ')" }

    $directory = if ($env:SOLSEM_WORKFLOWS_DIR) { $env:SOLSEM_WORKFLOWS_DIR } else {
        $productRoot = Invoke-LocalCiGit $RepositoryRoot 'rev-parse', '--show-toplevel'
        if (-not $productRoot) { throw "Not a git repository: $RepositoryRoot" }
        Join-Path (Split-Path -Parent $productRoot) 'Solsem-Consulting-Workflows'
    }
    $head = Invoke-LocalCiGit $directory 'rev-parse', 'HEAD'
    if (-not $head) { throw "Solsem-Consulting-Workflows not found at $directory; clone it there or set SOLSEM_WORKFLOWS_DIR." }
    if ($head -ne $pins[0]) {
        throw "Solsem-Consulting-Workflows at $directory is at $head, but $Yaml pins $($pins[0]). Run: git -C `"$directory`" fetch origin; git -C `"$directory`" checkout $($pins[0])"
    }
    return [IO.Path]::GetFullPath($directory)
}

Export-ModuleMember -Function Invoke-LocalCiRun, Invoke-LocalCiStep, Get-LocalCiSecret, Invoke-LocalCiBash, Get-LocalCiRun, Assert-LocalCiWorkflowsPin
