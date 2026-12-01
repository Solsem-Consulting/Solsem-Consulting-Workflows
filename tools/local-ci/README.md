# Local CI

Local versions of every workflow in `.github/workflows` and every composite action in `.github/actions`, for when GitHub Actions cannot run (see "Lokal CI når Actions ikke kan kjøre" in `docs/agent-regler.md`). Product repositories pin this repository by commit SHA and call these scripts, or build their own on `LocalCi.psm1`.

Needs PowerShell 7.2+ and git. Steps that are bash in the YAML need bash (Git Bash on Windows). Pester 5 runs the tests.

## Layout

| Path | Local version of |
|---|---|
| `<workflow>.ps1` | `.github/workflows/<workflow>.yml` (same base name) |
| `actions/<action>.ps1` | `.github/actions/<action>/action.yml` |
| `Assert-DotnetSdk.ps1` | `actions/setup-dotnet` (checks the installed SDK, installs nothing) |
| `Test-LocalCiParity.ps1` | Checks that the two sides match (below) |
| `tests/LocalCi.Tests.ps1` | Pester tests for the module and the parity check |

Each script takes the workflow or action inputs as parameters (`release_tag` and `release-tag` become `-ReleaseTag`), plus `-RepositoryRoot` (the "checkout"; default the current directory, or this repository for `workflow-*.ps1`) and `-Publish`. Run the shared workflows from the product repository root:

```powershell
pwsh <workflows>/tools/local-ci/SC-Build.ps1 -BuildTarget Product.slnx -TestProjects '["tests/Product.Tests/Product.Tests.csproj"]'
```

`run:` steps are not copied: the scripts run the step's `run:` block from the YAML file itself, with the step's `shell`. Only `uses:` steps have local code: checkout uses the working tree, artifacts are local directories (inputs such as `candidate_artifact` take a directory path), uploads land in `<run directory>/artifacts`, and `actions/setup-dotnet` only checks the installed SDK. Remote actions of this repository (for example `candidate-manifest@<sha>`) run from this checkout, not from the pinned SHA. `timeout_minutes` and retention inputs are accepted but have no local effect.

## Runs, logs and -Publish

Every run gets a directory under `$env:LOCAL_CI_ROOT` (default `<temp>/local-ci`), `<owner>_<repo>/<name>-<timestamp>`, with `RUNNER_TEMP`, the step summary (`summary.md`) and the step log (`steps.log`: time, `ok`/`fail`/`skipped`, duration, step name). The last lines of the console output give the commit SHA, the result and both paths, for the PR's `## Verification`.

Without `-Publish`, steps that change something outside the machine are skipped and logged as `skipped (needs -Publish)`: creating or uploading to a GitHub Release, and the approval in `SC-Approval.ps1`. With `-Publish` the approval asks the person at an interactive terminal (whose `gh` login must be in `-Approvers`) and fails without one. Agents do not pass `-Publish`.

## Secrets

`Get-LocalCiSecret -Name X` looks in this order and never prints the value:

1. Environment variable `X`.
2. SecretManagement secret `<repo>.X`, where `<repo>` is the repository name without owner (for example `cvsmia.NUGET_AUTH_TOKEN`).
3. SecretManagement secret `shared.X`.

SecretManagement (with SecretStore or another vault) is optional; without it only the environment is used. `github.token` has no local equivalent: `gh` uses its own login, and NuGet feeds need `NUGET_AUTH_TOKEN` or `GH_PACKAGES_READ_TOKEN`.

## GITHUB_* emulation

A run sets these unless they are already set (set one yourself to override it, for example `GITHUB_REF=refs/tags/v1.2.3`): `GITHUB_WORKSPACE`, `GITHUB_REPOSITORY` and `GITHUB_REPOSITORY_OWNER` (from the `origin` remote), `GITHUB_SHA`, `GITHUB_REF`, `GITHUB_REF_NAME` and `GITHUB_REF_TYPE` (branch, or a tag exactly at a detached HEAD; else the SHA with type `commit`), `GITHUB_EVENT_NAME=workflow_dispatch`, `GITHUB_ACTOR`, `GITHUB_RUN_ID` (timestamp), `GITHUB_RUN_NUMBER`, `GITHUB_RUN_ATTEMPT`, `GITHUB_SERVER_URL`, `GITHUB_API_URL`, `GITHUB_WORKFLOW`, `GITHUB_WORKFLOW_REF=<repo>/tools/local-ci@<ref>` (so signed evidence names a local run), `RUNNER_OS`, `RUNNER_ARCH`, `RUNNER_TEMP` and `LOCAL_CI=true`. `GITHUB_ACTIONS` and `GITHUB_TOKEN` are not set. `GITHUB_STEP_SUMMARY` is per run; `GITHUB_OUTPUT`, `GITHUB_ENV` and `GITHUB_PATH` are per step and work as on a runner. The environment is restored when the run ends.

## Module API (`LocalCi.psm1`)

| Function | Purpose |
|---|---|
| `Invoke-LocalCiRun -Name <n> [-RepositoryRoot <p>] [-Publish] [-Environment @{}] { … }` | One workflow or action run: emulation, run directory, step log, summary, environment restore. Returns the block's output (the workflow outputs). Called inside another run, it joins that run and prefixes its step names with `<n>/`. |
| `Invoke-LocalCiStep -Name <step> { … }` or `-Yaml <file>` `[-If <bool>] [-RequiresPublish] [-Environment @{}]` | One step, like `if:` and `env:`. With `-Yaml`, runs that step's `run:` block from the file. Fails on a throw or a non-zero `$LASTEXITCODE`. Returns the step outputs as a hashtable. |
| `Get-LocalCiSecret -Name <X> [-Required]` | Secret lookup above. |
| `Invoke-LocalCiBash -File <f> [-Arguments …]` or `-Command <c>` | bash like `shell: bash` (Git Bash on Windows). |
| `Get-LocalCiRun` | The active run (repository, SHA, run directory, steps), or `$null`. |

## Parity

`Test-LocalCiParity.ps1 [-RepositoryRoot <p>]` fails when a workflow or action has no local script, an input has no parameter (or a parameter has no input), or the script's `Invoke-LocalCiStep -Name '…'` names differ from the YAML step names. Change a workflow and its script in the same PR. `workflow-validation.yml` and `workflow-validation.ps1` run the parity check and the Pester tests.
