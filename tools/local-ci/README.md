# Local CI

Local versions of every workflow in `.github/workflows` and every composite action in `.github/actions`, for when GitHub Actions cannot run (see `docs/agent-regler/lokal-ci.md`). Product repositories pin this repository by commit SHA and call these scripts, or build their own on `LocalCi.psm1`. Conventions, secrets and who runs what, for all repositories: [`docs/lokal-ci.md` in Solsem-Consulting-Ops](https://github.com/Solsem-Consulting/Solsem-Consulting-Ops/blob/main/docs/lokal-ci.md) (private).

Needs PowerShell 7.2+ and git. Steps that are bash in the YAML need bash (Git Bash on Windows). Pester 5 runs the tests.

## Layout

| Path | Local version of |
|---|---|
| `<workflow>.ps1` | `.github/workflows/<workflow>.yml` (same base name) |
| `actions/<action>.ps1` | `.github/actions/<action>/action.yml` |
| `lib/Assert-DotnetSdk.ps1` | `actions/setup-dotnet` (checks the installed SDK, installs nothing) |
| `lib/Set-LocalCiSecret.ps1` | Nothing: adds a secret to the vault without echoing it, or checks which secrets are there ([Secrets](#secrets)) |
| `Test-LocalCiParity.ps1` | Checks that the two sides match (below) |
| `tests/LocalCi.Tests.ps1` | Pester tests for the module and the parity check |

Each script takes the workflow or action inputs as parameters (`release_tag` and `release-tag` become `-ReleaseTag`), plus `-RepositoryRoot` (the "checkout"; default the current directory, or this repository for `workflow-*.ps1`) and `-Publish`. Run the shared workflows from the product repository root:

```powershell
pwsh <workflows>/tools/local-ci/SC-Build.ps1 -BuildTarget Product.slnx -TestProjects '["tests/Product.Tests/Product.Tests.csproj"]'
```

`run:` steps are not copied: the scripts run the step's `run:` block from the YAML file itself, with the step's `shell`. Only `uses:` steps have local code: checkout uses the working tree, artifacts are local directories (inputs such as `candidate_artifact` take a directory path), uploads land in `<run directory>/artifacts`, and `actions/setup-dotnet` only checks the installed SDK. Remote actions of this repository (for example `candidate-manifest@<sha>`) run from this checkout, not from the pinned SHA. `timeout_minutes` and retention inputs are accepted but have no local effect.

## Runs, logs and -Publish

Each run writes `artifacts/local-ci/<name>/` in the repository it runs against (replaced on the next run; `/artifacts/` is in `.gitignore`; `$env:LOCAL_CI_ROOT` moves it): the step summary (`summary.md`), the step log (`steps.log`: time, `ok`/`fail`/`skipped`, duration, step name) and uploaded artifacts under `artifacts/`. `RUNNER_TEMP` is a temporary directory outside the repository, deleted when the run ends, also on failure. The last lines of the console output give the commit SHA, the result and both paths, for the PR's `## Verification`.

Without `-Publish`, steps that change something outside the machine are skipped and logged as `skipped (needs -Publish)`, after a dry run that shows what would be sent: creating or uploading to a GitHub Release, and the approval in `SC-Approval.ps1`. Signing evidence is local and runs without `-Publish`, but needs the signing secrets, which only the owner's PC has. With `-Publish` the approval asks the person at an interactive terminal (whose `gh` login must be in `-Approvers`) and fails without one. Agents do not pass `-Publish`.

## Secrets

`Get-LocalCiSecret -Name X` looks in this order and never prints the value:

1. Environment variable `X`.
2. SecretManagement secret `<repo>.X`, where `<repo>` is the repository name without owner (for example `cvsmia.NUGET_AUTH_TOKEN`).
3. SecretManagement secret `shared.X`.

Variables (`vars.X`, for example `RELEASE_SIGNING_PUBLIC_KEY`) use the same lookup. A required secret or variable that is missing stops the run before its first step, naming what is missing. SecretManagement with SecretStore is optional; without it only the environment is used. `github.token` is replaced by the `gh` login: `gh` calls use it directly, and `SC-Build`/`SC-Quality` fall back to `gh auth token` when neither NuGet secret is set.

When a required secret is missing and the vault reported an error (for example `Store file integrity check failed`), the run stops with that error in its message. An environment variable wins over the vault: remove ones set by hand (`Remove-Item Env:RELEASE_SIGNING_KEY, Env:RELEASE_SIGNING_PASSWORD -ErrorAction Ignore`) once the vault works, or the vault is never read.

`release-publish.ps1 -PublicKey` takes the lines `gh variable get RELEASE_SIGNING_PUBLIC_KEY` returns and joins them, so `-PublicKey (gh variable get RELEASE_SIGNING_PUBLIC_KEY -R Solsem-Consulting/<repo>)` works.

### Rebuilding the SecretStore vault (owner's PC)

Run these in one `pwsh` window at the root of a `Solsem-Consulting-Workflows` checkout. No step puts a value on a command line, so nothing reaches the PSReadLine history. Never paste values into chat, issues or logs.

**1. Wrong password or broken store?** `Unlock-SecretStore` gives the same `Store file integrity check failed` message for both, so tell them apart like this:

```powershell
Get-SecretVault                       # the vault name and module (Microsoft.PowerShell.SecretStore)
$store = Join-Path $env:LOCALAPPDATA 'Microsoft\PowerShell\secretmanagement\localstore'
Get-ChildItem $store | Select-Object Name, Length, LastWriteTime
Unlock-SecretStore                    # prompts; type the password from the password manager, once
```

- Unlock works: it was the password. Nothing to rebuild; go to step 4.
- Unlock fails with the password you are sure of (from the password manager), or a file in `localstore` is 0 bytes: treat the store as broken and go on. Without a sure password the two cases cannot be told apart, and the fix is the same.

**2. Back up, then reset.** `Reset-SecretStore` deletes every secret in the store. The backup is still encrypted with the old password; keep it on this PC only (not OneDrive, not git), in case the old password turns up later.

```powershell
$backup = Join-Path $env:USERPROFILE "secretstore-backup-$(Get-Date -Format yyyyMMdd-HHmm)"
Copy-Item $store $backup -Recurse
Reset-SecretStore -Authentication Password -Interaction Prompt -PasswordTimeout 900 -Force   # asks for a new password twice; save it in the password manager
```

If `Get-SecretVault` showed no SecretStore vault, or `Test-SecretVault -Name <vault>` fails after the reset, register it again (`<vault>` is the name `Get-SecretVault` showed, for example `LocalStore`):

```powershell
Unregister-SecretVault -Name <vault> -ErrorAction Ignore
Register-SecretVault -Name <vault> -ModuleName Microsoft.PowerShell.SecretStore -DefaultVault
```

**3. Add the secrets again** with `lib/Set-LocalCiSecret.ps1`. `-FromFile` reads a whole file (for multi-line values); without it the script asks with a hidden prompt. Use `shared` for values every repository uses, `<repo>` (repository name without owner, for example `cvsmia` or `KaremoSuite`) for values only one uses; `<repo>.X` wins over `shared.X`.

```powershell
$set = './tools/local-ci/lib/Set-LocalCiSecret.ps1'
& $set -Scope shared -Name RELEASE_SIGNING_KEY -FromFile <path to cosign.key>   # the whole file
& $set -Scope shared -Name RELEASE_SIGNING_PASSWORD                             # hidden prompt
& $set -Scope shared -Name RELEASE_SIGNING_PUBLIC_KEY -FromFile <path to cosign.pub>   # optional: or pass -PublicKey
& $set -Scope shared -Name NUGET_AUTH_TOKEN                                     # or GH_PACKAGES_READ_TOKEN; optional, the gh login is the fallback
& $set -Scope cvsmia -Name <NAME>                                              # a product's own secret, for example one of its FTP_* names
```

The names a product needs are the `Get-LocalCiSecret -Name` calls in its `tools/local-ci` scripts and in this directory (`RELEASE_SIGNING_*`, `NUGET_AUTH_TOKEN`, `GH_PACKAGES_READ_TOKEN`); product secrets such as `FTP_*` keep the names the product's scripts read.

**4. Check without printing values.**

```powershell
& $set -Check -Repository cvsmia, KaremoSuite                                   # Found: <repo>.X, shared.X or missing
& $set -Check -Repository cvsmia -Names <NAME>, <NAME>                        # a product's own names
Get-ChildItem Env: | Where-Object Name -match '^(RELEASE_SIGNING_|NUGET_AUTH_TOKEN|GH_PACKAGES_READ_TOKEN|FTP_)' | Select-Object Name   # should be empty
```

Then run `release-publish.ps1` without `-Publish` from the product repository (a dry run): it reads the key and password from the vault and signs and verifies the evidence locally, which proves the password fits the key, and only lists what it would attach.

**5. Clean up after setting values by hand.** If values were set as environment variables earlier, close that window, remove any user-level copies (`[Environment]::SetEnvironmentVariable('RELEASE_SIGNING_PASSWORD', $null, 'User')`, same for the key), and delete lines with values from the history file `(Get-PSReadLineOption).HistorySavePath`. A password that was in that file may be worth changing.

## GITHUB_* emulation

A run sets these unless they are already set (set one yourself to override it, for example `GITHUB_REF=refs/tags/v1.2.3`): `GITHUB_WORKSPACE`, `GITHUB_REPOSITORY` and `GITHUB_REPOSITORY_OWNER` (from the `origin` remote), `GITHUB_SHA`, `GITHUB_REF`, `GITHUB_REF_NAME` and `GITHUB_REF_TYPE` (branch, or a tag exactly at a detached HEAD; else the SHA with type `commit`), `GITHUB_EVENT_NAME=workflow_dispatch`, `GITHUB_ACTOR`, `GITHUB_RUN_ID` (timestamp), `GITHUB_RUN_NUMBER`, `GITHUB_RUN_ATTEMPT`, `GITHUB_SERVER_URL`, `GITHUB_API_URL`, `GITHUB_WORKFLOW`, `GITHUB_WORKFLOW_REF=<repo>/tools/local-ci@<ref>` (so signed evidence names a local run), `RUNNER_OS`, `RUNNER_ARCH`, `RUNNER_TEMP` and `LOCAL_CI=true`. `GITHUB_ACTIONS` and `GITHUB_TOKEN` are not set. `GITHUB_STEP_SUMMARY` is per run; `GITHUB_OUTPUT`, `GITHUB_ENV` and `GITHUB_PATH` are per step and work as on a runner. The environment is restored when the run ends.

## Module API (`LocalCi.psm1`)

| Function | Purpose |
|---|---|
| `Invoke-LocalCiRun -Name <n> [-RepositoryRoot <p>] [-Publish] [-Environment @{}] { … }` | One workflow or action run: emulation, run directory, step log, summary, environment restore. Returns the block's output (the workflow outputs). Called inside another run, it joins that run and prefixes its step names with `<n>/`. |
| `Invoke-LocalCiStep -Name <step> { … }` or `-Yaml <file>` `[-If <bool>] [-RequiresPublish [-DryRun { … }]] [-Environment @{}]` | One step, like `if:` and `env:`. With `-Yaml`, runs that step's `run:` block from the file. Fails on a throw or a non-zero `$LASTEXITCODE`. Returns the step outputs as a hashtable. |
| `Get-LocalCiSecret -Name <X> [-Required]` | Secret lookup above. |
| `Invoke-LocalCiBash -File <f> [-Arguments …]` or `-Command <c>` | bash like `shell: bash` (Git Bash on Windows). |
| `Get-LocalCiRun` | The active run (repository, SHA, run directory, steps), or `$null`. |
| `Assert-LocalCiWorkflowsPin -Yaml <product workflow> [-RepositoryRoot <p>]` | For product repositories: finds this repository in `$env:SOLSEM_WORKFLOWS_DIR`, else `../Solsem-Consulting-Workflows`, and stops unless it is at the SHA the product workflow pins. Returns its path. |


## Parity

`Test-LocalCiParity.ps1 [-RepositoryRoot <p>]` fails when a workflow or action has no local script, a script in `tools/local-ci/` or `tools/local-ci/actions/` has no workflow or action (helpers go in `lib/`), an input has no parameter (or a parameter has no input), or the script's `Invoke-LocalCiStep -Name '…'` names differ from the YAML step names. Change a workflow and its script in the same PR. `workflow-validation.yml` and `workflow-validation.ps1` run the parity check and the Pester tests.
