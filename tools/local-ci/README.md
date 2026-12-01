# Local CI

Local versions of every workflow in `.github/workflows` and every composite action in `.github/actions`, for when GitHub Actions cannot run (see "Lokal CI når Actions ikke kan kjøre" in `docs/agent-regler.md`). Product repositories pin this repository by commit SHA and call these scripts, or build their own on `LocalCi.psm1`. Conventions and the job map for all repositories: [`docs/lokal-ci.md` in Solsem-Consulting-Ops](https://github.com/Solsem-Consulting/Solsem-Consulting-Ops/blob/main/docs/lokal-ci.md) (private).

Needs PowerShell 7.2+ and git. Steps that are bash in the YAML need bash (Git Bash on Windows). Pester 5 runs the tests.

## Layout

| Path | Local version of |
|---|---|
| `<workflow>.ps1` | `.github/workflows/<workflow>.yml` (same base name) |
| `actions/<action>.ps1` | `.github/actions/<action>/action.yml` |
| `lib/Assert-DotnetSdk.ps1` | `actions/setup-dotnet` (checks the installed SDK, installs nothing) |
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
