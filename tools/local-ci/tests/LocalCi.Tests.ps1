#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.0' }

BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..' 'LocalCi.psm1') -Force

    function New-TestRepository {
        $path = Join-Path ([IO.Path]::GetTempPath()) "localci-$([guid]::NewGuid().ToString('N'))"
        New-Item -ItemType Directory -Path $path | Out-Null
        git -C $path init -q -b main
        git -C $path -c user.name=t -c user.email=t@example.invalid commit -q --allow-empty -m init
        git -C $path remote add origin https://github.com/acme/widget.git
        return $path
    }

    # The suite also runs inside Actions and inside a local run, where GITHUB_* is already set.
    $script:savedEnvironment = @{}
    Get-ChildItem Env: | Where-Object Name -match '^(GITHUB_|RUNNER_|LOCAL_CI)' | ForEach-Object {
        $script:savedEnvironment[$_.Name] = $_.Value
        Remove-Item -LiteralPath "Env:$($_.Name)"
    }

    $script:repo = New-TestRepository
    $env:LOCAL_CI_ROOT = Join-Path $script:repo '.runs'
    $script:yaml = Join-Path $script:repo 'steps.yml'
    @'
jobs:
  test:
    steps:
      - name: Pwsh step
        shell: pwsh
        run: |
          "pwsh=$env:INPUT_VALUE" | Out-File -FilePath $env:GITHUB_OUTPUT -Append -Encoding utf8

      - name: "Bash step"
        shell: bash
        run: |
          set -euo pipefail
          echo "bash=$INPUT_VALUE" >> "$GITHUB_OUTPUT"

      - name: Single line
        shell: pwsh
        run: '"single=it''s" | Out-File -FilePath $env:GITHUB_OUTPUT -Append'

      - name: Failing pwsh
        shell: pwsh
        run: |
          cmd-that-does-not-exist-xyz

      - name: Expression
        shell: bash
        run: echo "${{ github.sha }}"
'@ | Set-Content -LiteralPath $script:yaml -Encoding utf8
}

AfterAll {
    Remove-Item -LiteralPath $script:repo -Recurse -Force -ErrorAction Ignore
    Remove-Item Env:LOCAL_CI_ROOT -ErrorAction Ignore
    foreach ($name in $script:savedEnvironment.Keys) { Set-Item -LiteralPath "Env:$name" -Value $script:savedEnvironment[$name] }
}

Describe 'Invoke-LocalCiRun' {
    It 'emulates GITHUB_* and restores the environment' {
        $env:GITHUB_REF = $null
        $seen = Invoke-LocalCiRun -Name 'demo' -RepositoryRoot $script:repo {
            [pscustomobject]@{
                Repository = $env:GITHUB_REPOSITORY
                Ref        = $env:GITHUB_REF
                RefType    = $env:GITHUB_REF_TYPE
                Sha        = $env:GITHUB_SHA
                Temp       = $env:RUNNER_TEMP
                Workspace  = $env:GITHUB_WORKSPACE
                Location   = (Get-Location).Path
            }
        }
        $seen.Repository | Should -Be 'acme/widget'
        $seen.Ref | Should -Be 'refs/heads/main'
        $seen.RefType | Should -Be 'branch'
        $seen.Sha | Should -Be (git -C $script:repo rev-parse HEAD)
        $seen.Location | Should -Be $seen.Workspace
        Test-Path -LiteralPath $seen.Temp | Should -BeFalse
        $env:GITHUB_REPOSITORY | Should -BeNullOrEmpty
        $env:GITHUB_REF | Should -BeNullOrEmpty
        Get-LocalCiRun | Should -BeNullOrEmpty
    }

    It 'keeps GITHUB_* values already in the environment' {
        $env:GITHUB_REF = 'refs/tags/v9.9.9'
        try {
            $ref = Invoke-LocalCiRun -Name 'demo' -RepositoryRoot $script:repo { $env:GITHUB_REF }
            $ref | Should -Be 'refs/tags/v9.9.9'
        }
        finally { $env:GITHUB_REF = $null }
    }

    It 'logs nested runs under the outer run with a prefix' {
        $steps = Invoke-LocalCiRun -Name 'outer' -RepositoryRoot $script:repo {
            Invoke-LocalCiRun -Name 'inner' { Invoke-LocalCiStep -Name 'step' { } | Out-Null }
            (Get-LocalCiRun).Steps.Name
        }
        $steps | Should -Be 'inner/step'
    }
}

Describe 'Invoke-LocalCiStep' {
    It 'returns step outputs, including multiline values' {
        $outputs = Invoke-LocalCiRun -Name 'demo' -RepositoryRoot $script:repo {
            Invoke-LocalCiStep -Name 'outputs' {
                'simple=1' | Out-File -FilePath $env:GITHUB_OUTPUT -Append
                @('text<<EOF_X', 'a', 'b', 'EOF_X') | Out-File -FilePath $env:GITHUB_OUTPUT -Append
            }
        }
        $outputs['simple'] | Should -Be '1'
        $outputs['text'] | Should -Be "a`nb"
    }

    It 'applies GITHUB_ENV to later steps and step env only to its own step' {
        $result = Invoke-LocalCiRun -Name 'demo' -RepositoryRoot $script:repo {
            Invoke-LocalCiStep -Name 'set' -Environment @{ STEP_ONLY = 'x' } {
                'FROM_ENV_FILE=yes' | Out-File -FilePath $env:GITHUB_ENV -Append
            } | Out-Null
            Invoke-LocalCiStep -Name 'read' {
                "seen=$env:FROM_ENV_FILE/$env:STEP_ONLY" | Out-File -FilePath $env:GITHUB_OUTPUT -Append
            }
        }
        $result['seen'] | Should -Be 'yes/'
        $env:FROM_ENV_FILE | Should -BeNullOrEmpty
    }

    It 'fails on a non-zero exit code and logs the failure' {
        { Invoke-LocalCiRun -Name 'failing' -RepositoryRoot $script:repo {
                Invoke-LocalCiStep -Name 'native fails' { pwsh -NoProfile -Command 'exit 3' }
            } } | Should -Throw '*exited with code 3*'
        $log = Get-ChildItem -LiteralPath $env:LOCAL_CI_ROOT -Recurse -Filter 'steps.log' |
            Where-Object { $_.Directory.Name -eq 'failing' }
        Get-Content -LiteralPath $log.FullName -Raw | Should -Match "fail`t[0-9.]+s`tnative fails"
    }

    It 'skips steps whose condition is false or that need -Publish' {
        $names = Invoke-LocalCiRun -Name 'demo' -RepositoryRoot $script:repo {
            Invoke-LocalCiStep -Name 'conditional' -If $false { throw 'must not run' } | Out-Null
            Invoke-LocalCiStep -Name 'publish' -RequiresPublish { throw 'must not run' } | Out-Null
            (Get-LocalCiRun).Steps | ForEach-Object { "$($_.Name):$($_.Result):$($_.Note)" }
        }
        $names | Should -Be @('conditional:skipped:condition false', 'publish:skipped:needs -Publish')
    }

    It 'runs the dry run of a -RequiresPublish step without -Publish' {
        $shown = Invoke-LocalCiRun -Name 'demo' -RepositoryRoot $script:repo {
            Invoke-LocalCiStep -Name 'publish' -RequiresPublish -DryRun { Write-Host 'would send x' } { throw 'must not run' } 6>&1 | Out-String
        }
        $shown | Should -Match 'would send x'
    }

    It 'runs -RequiresPublish steps with -Publish' {
        $ran = Invoke-LocalCiRun -Name 'demo' -RepositoryRoot $script:repo -Publish {
            Invoke-LocalCiStep -Name 'publish' -RequiresPublish { 'ran=yes' | Out-File -FilePath $env:GITHUB_OUTPUT -Append }
        }
        $ran['ran'] | Should -Be 'yes'
    }

    It 'runs pwsh, bash and single-line run blocks from YAML' {
        $outputs = Invoke-LocalCiRun -Name 'demo' -RepositoryRoot $script:repo {
            $pwshOut = Invoke-LocalCiStep -Name 'Pwsh step' -Yaml $script:yaml -Environment @{ INPUT_VALUE = 'p' }
            $bashOut = Invoke-LocalCiStep -Name 'Bash step' -Yaml $script:yaml -Environment @{ INPUT_VALUE = 'b' }
            $lineOut = Invoke-LocalCiStep -Name 'Single line' -Yaml $script:yaml
            @{ pwsh = $pwshOut['pwsh']; bash = $bashOut['bash']; single = $lineOut['single'] }
        }
        $outputs.pwsh | Should -Be 'p'
        $outputs.bash | Should -Be 'b'
        $outputs.single | Should -Be "it's"
    }

    It 'fails a YAML pwsh step that fails like the runner does' {
        { Invoke-LocalCiRun -Name 'demo' -RepositoryRoot $script:repo {
                Invoke-LocalCiStep -Name 'Failing pwsh' -Yaml $script:yaml
            } } | Should -Throw
    }

    It 'rejects run blocks with expressions' {
        { Invoke-LocalCiRun -Name 'demo' -RepositoryRoot $script:repo {
                Invoke-LocalCiStep -Name 'Expression' -Yaml $script:yaml
            } } | Should -Throw '*move the value to env*'
    }
}

Describe 'Get-LocalCiSecret' {
    BeforeAll {
        $global:LocalCiTestStore = @{}
        function global:Get-Secret {
            param([string]$Name, [switch]$AsPlainText)
            if ($global:LocalCiTestStoreError) { throw $global:LocalCiTestStoreError }
            if (-not $global:LocalCiTestStore.ContainsKey($Name)) { throw "not found: $Name" }
            return $global:LocalCiTestStore[$Name]
        }
    }
    AfterAll {
        Remove-Item Function:\Get-Secret -ErrorAction Ignore
        Remove-Variable -Name LocalCiTestStore -Scope Global -ErrorAction Ignore
    }

    It 'prefers the environment, then <repo>.X, then shared.X' {
        $global:LocalCiTestStore = @{ 'widget.LOCALCI_TEST' = 'repo'; 'shared.LOCALCI_TEST' = 'shared' }
        Invoke-LocalCiRun -Name 'demo' -RepositoryRoot $script:repo {
            $env:LOCALCI_TEST = 'env'
            Get-LocalCiSecret -Name 'LOCALCI_TEST' | Should -Be 'env'
            $env:LOCALCI_TEST = $null
            Get-LocalCiSecret -Name 'LOCALCI_TEST' | Should -Be 'repo'
            $global:LocalCiTestStore.Remove('widget.LOCALCI_TEST')
            Get-LocalCiSecret -Name 'LOCALCI_TEST' | Should -Be 'shared'
        }
    }

    It 'returns null, or throws with -Required, when the secret is missing' {
        $global:LocalCiTestStore = @{}
        Invoke-LocalCiRun -Name 'demo' -RepositoryRoot $script:repo {
            Get-LocalCiSecret -Name 'LOCALCI_MISSING' | Should -BeNullOrEmpty
            { Get-LocalCiSecret -Name 'LOCALCI_MISSING' -Required } | Should -Throw "*'widget.LOCALCI_MISSING'*"
        }
    }

    It 'names the vault error when the store cannot be opened' {
        $global:LocalCiTestStore = @{}
        $global:LocalCiTestStoreError = 'Store file integrity check failed.'
        try {
            Invoke-LocalCiRun -Name 'demo' -RepositoryRoot $script:repo {
                { Get-LocalCiSecret -Name 'LOCALCI_MISSING' -Required } | Should -Throw '*Last SecretManagement error: Store file integrity check failed.*'
            }
        }
        finally { Remove-Variable -Name LocalCiTestStoreError -Scope Global -ErrorAction Ignore }
    }
}

Describe 'Set-LocalCiSecret.ps1' {
    BeforeAll {
        $script:setSecret = Join-Path $PSScriptRoot '..' 'lib' 'Set-LocalCiSecret.ps1'
        $global:LocalCiTestStore = @{}
        function global:Set-Secret {
            param([string]$Name, [object]$Secret, [securestring]$SecureStringSecret, [string]$Vault)
            $global:LocalCiTestStore[$Name] = if ($SecureStringSecret) { (New-Object PSCredential 'x', $SecureStringSecret).GetNetworkCredential().Password } else { $Secret }
        }
        function global:Get-SecretInfo {
            param([string]$Vault)
            $global:LocalCiTestStore.Keys | ForEach-Object { [pscustomobject]@{ Name = $_ } }
        }
    }
    AfterAll {
        Remove-Item Function:\Set-Secret, Function:\Get-SecretInfo -ErrorAction Ignore
        Remove-Variable -Name LocalCiTestStore -Scope Global -ErrorAction Ignore
    }
    BeforeEach { $global:LocalCiTestStore = @{} }

    It 'stores a multi-line file unchanged as <scope>.<name>' {
        $file = Join-Path $script:repo 'synthetic.key'
        [IO.File]::WriteAllText($file, "-----BEGIN SYNTHETIC-----`nline`n-----END SYNTHETIC-----`n")
        & $script:setSecret -Scope shared -Name LOCALCI_TEST -FromFile $file 6>$null
        $global:LocalCiTestStore['shared.LOCALCI_TEST'] | Should -BeExactly "-----BEGIN SYNTHETIC-----`nline`n-----END SYNTHETIC-----`n"
    }

    It 'reads a value from a hidden prompt and never prints it' {
        Mock Read-Host { ConvertTo-SecureString 'synthetic-value' -AsPlainText -Force } -ParameterFilter { $AsSecureString }
        $output = & $script:setSecret -Scope widget -Name LOCALCI_TEST 6>&1 | Out-String
        $global:LocalCiTestStore['widget.LOCALCI_TEST'] | Should -BeExactly 'synthetic-value'
        $output | Should -Not -Match 'synthetic-value'
        $output | Should -Match 'Stored widget.LOCALCI_TEST'
    }

    It 'refuses an empty value' {
        Mock Read-Host { [securestring]::new() } -ParameterFilter { $AsSecureString }
        { & $script:setSecret -Scope widget -Name LOCALCI_TEST } | Should -Throw '*No value entered*'
        $global:LocalCiTestStore.Count | Should -Be 0
    }

    It 'reports which secret each repository would use' {
        $global:LocalCiTestStore = @{ 'widget.LOCALCI_TEST' = 'a'; 'shared.LOCALCI_TEST' = 'b'; 'shared.LOCALCI_OTHER' = 'c' }
        $result = & $script:setSecret -Check -Repository widget, gadget -Names LOCALCI_TEST, LOCALCI_OTHER, LOCALCI_MISSING
        ($result | ForEach-Object { "$($_.Repository) $($_.Name) $($_.Found)" }) | Should -Be @(
            'widget LOCALCI_TEST widget.LOCALCI_TEST'
            'widget LOCALCI_OTHER shared.LOCALCI_OTHER'
            'widget LOCALCI_MISSING missing'
            'gadget LOCALCI_TEST shared.LOCALCI_TEST'
            'gadget LOCALCI_OTHER shared.LOCALCI_OTHER'
            'gadget LOCALCI_MISSING missing'
        )
    }
}

Describe 'release-publish action: Attach evidence to the GitHub Release' {
    BeforeAll {
        $script:actionPath = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..' '..' '..' '.github' 'actions' 'release-publish'))
        $script:fakeBin = Join-Path $script:repo 'fake-bin'
        $script:ghLog = Join-Path $script:repo 'gh.log'
        New-Item -ItemType Directory -Path $script:fakeBin, (Join-Path $script:repo 'evidence'), (Join-Path $script:repo 'release') -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $script:repo 'evidence' 'SHA256SUMS') -Value 'synthetic'
        # Fake gh: the release does not exist yet; every call is logged.
        [IO.File]::WriteAllText((Join-Path $script:fakeBin 'gh'), "#!/usr/bin/env bash`necho `"`$*`" >> `"`$GH_LOG`"`n[ `"`$1 `$2`" = 'release view' ] && exit 1`nexit 0`n")
        if (-not $IsWindows) { chmod +x (Join-Path $script:fakeBin 'gh') }

        function Invoke-AttachStep([string]$Version, [string]$Prerelease) {
            Remove-Item -LiteralPath $script:ghLog -ErrorAction Ignore
            $savedPath = $env:PATH
            $env:PATH = "$($script:fakeBin)$([IO.Path]::PathSeparator)$savedPath"
            try {
                Invoke-LocalCiRun -Name 'demo' -RepositoryRoot $script:repo -Publish {
                    Invoke-LocalCiStep -Name 'Attach evidence to the GitHub Release' -Yaml (Join-Path $script:actionPath 'action.yml') -Environment @{
                        GITHUB_ACTION_PATH = $script:actionPath
                        GH_LOG             = $script:ghLog
                        GH_REPO            = 'acme/widget'
                        TAG                = "v$Version"
                        RELEASE_DIR        = Join-Path $script:repo 'release'
                        EVIDENCE_DIR       = Join-Path $script:repo 'evidence'
                        RELEASE_ASSETS     = ''
                        MAKE_LATEST        = 'true'
                        VERSION            = $Version
                        PRERELEASE         = $Prerelease
                    } | Out-Null
                } 6>$null
            }
            finally { $env:PATH = $savedPath }
            return @(Get-Content -LiteralPath $script:ghLog | Where-Object { $_ -like 'release create*' })
        }
    }

    It 'creates a pre-release, not latest, for a SemVer pre-release version' {
        Invoke-AttachStep -Version '0.0.0-beta.321' -Prerelease 'auto' | Should -Be 'release create v0.0.0-beta.321 --verify-tag --generate-notes --title v0.0.0-beta.321 --prerelease --latest=false'
    }

    It 'creates a normal release for a plain version, or when prerelease is false' {
        Invoke-AttachStep -Version '1.2.3+build.7' -Prerelease 'auto' | Should -Be 'release create v1.2.3+build.7 --verify-tag --generate-notes --title v1.2.3+build.7 --latest=true'
        Invoke-AttachStep -Version '1.2.3-rc.1' -Prerelease 'false' | Should -Be 'release create v1.2.3-rc.1 --verify-tag --generate-notes --title v1.2.3-rc.1 --latest=true'
    }

    It 'rejects an unknown prerelease value' {
        { Invoke-AttachStep -Version '1.2.3' -Prerelease 'yes' } | Should -Throw
    }
}

Describe 'Test-LocalCiParity.ps1' {
    BeforeAll { $script:parity = Join-Path $PSScriptRoot '..' 'Test-LocalCiParity.ps1' }

    It 'passes for this repository' {
        { & $script:parity 6>$null } | Should -Not -Throw
    }

    It 'reports missing scripts, parameters and steps' {
        $root = Join-Path $script:repo 'parity'
        New-Item -ItemType Directory -Path (Join-Path $root '.github' 'workflows'), (Join-Path $root '.github' 'actions' 'act'), (Join-Path $root 'tools' 'local-ci') -Force | Out-Null
        @'
on:
  workflow_call:
    inputs:
      release_tag:
        type: string
jobs:
  a:
    steps:
      - name: First
        run: echo
      - name: Second
        run: echo
'@ | Set-Content -LiteralPath (Join-Path $root '.github' 'workflows' 'wf.yml')
        "runs:`n  using: composite`n  steps: []" | Set-Content -LiteralPath (Join-Path $root '.github' 'actions' 'act' 'action.yml')
        @'
param([string]$Other, [string]$RepositoryRoot)
Invoke-LocalCiStep -Name 'First' { }
Invoke-LocalCiStep -Name 'Third' { }
'@ | Set-Content -LiteralPath (Join-Path $root 'tools' 'local-ci' 'wf.ps1')
        'param()' | Set-Content -LiteralPath (Join-Path $root 'tools' 'local-ci' 'orphan.ps1')

        $lines = [Collections.Generic.List[string]]::new()
        try { & $script:parity -RepositoryRoot $root 6>&1 | ForEach-Object { $lines.Add([string]$_) } }
        catch { $lines.Add($_.Exception.Message) }
        $output = $lines -join "`n"
        $output | Should -Match 'missing parameter -ReleaseTag'
        $output | Should -Match 'parameter -Other is not an input'
        $output | Should -Match "missing step 'Second'"
        $output | Should -Match "step 'Third' is not in"
        $output | Should -Match 'act.ps1'
        $output | Should -Match 'orphan.ps1: no .github/workflows/orphan.yml'
        $output | Should -Match 'parity failed with 6 error'
    }
}

Describe 'Assert-LocalCiWorkflowsPin' {
    BeforeAll {
        $script:workflows = New-TestRepository
        $script:pinned = git -C $script:workflows rev-parse HEAD
        $script:productYaml = Join-Path $script:repo 'product.yml'
    }
    AfterAll {
        Remove-Item -LiteralPath $script:workflows -Recurse -Force -ErrorAction Ignore
        Remove-Item Env:SOLSEM_WORKFLOWS_DIR -ErrorAction Ignore
    }

    It 'returns the checkout when it is at the pinned SHA' {
        "    uses: Solsem-Consulting/Solsem-Consulting-Workflows/.github/workflows/SC-Build.yml@$($script:pinned) # x" |
            Set-Content -LiteralPath $script:productYaml
        $env:SOLSEM_WORKFLOWS_DIR = $script:workflows
        Assert-LocalCiWorkflowsPin -Yaml $script:productYaml -RepositoryRoot $script:repo | Should -Be ([IO.Path]::GetFullPath($script:workflows))
    }

    It 'stops when the checkout is at another SHA' {
        '      - uses: Solsem-Consulting/Solsem-Consulting-Workflows/.github/actions/release-tag-check@0123456789abcdef0123456789abcdef01234567 # x' |
            Set-Content -LiteralPath $script:productYaml
        $env:SOLSEM_WORKFLOWS_DIR = $script:workflows
        { Assert-LocalCiWorkflowsPin -Yaml $script:productYaml -RepositoryRoot $script:repo } | Should -Throw '*pins 0123456789abcdef*'
    }

    It 'stops when the workflow pins more than one SHA' {
        @(
            "uses: Solsem-Consulting/Solsem-Consulting-Workflows/a.yml@$($script:pinned)"
            'uses: Solsem-Consulting/Solsem-Consulting-Workflows/b.yml@0123456789abcdef0123456789abcdef01234567'
        ) | Set-Content -LiteralPath $script:productYaml
        { Assert-LocalCiWorkflowsPin -Yaml $script:productYaml -RepositoryRoot $script:repo } | Should -Throw '*more than one SHA*'
    }
}
