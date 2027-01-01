# Agent notes

Lessons for agent sessions in this repository. Rules belong in `AGENTS.md` or `docs/agent-regler.md`; status belongs in `Agentstatus` (#35).

## Environment quirks

- Solsem-Consulting-Ops is private: `raw.githubusercontent.com` returns 404 for its files. When a task needs one, `add_repo` (read), then `gh api repos/Solsem-Consulting/Solsem-Consulting-Ops/contents/<path> -H 'Accept: application/vnd.github.raw'` (worked for #91). Never change Ops.
- Cloud sessions lack ShellCheck: `apt-get install -y shellcheck` before `tools/local-ci/workflow-validation.ps1`. actionlint, Syft and cosign are downloaded by the scripts.
- PowerShell Gallery is blocked (403), so `Install-Module` fails. Pester 5 comes from nuget.org: download `https://api.nuget.org/v3-flatcontainer/pester/<v>/pester.<v>.nupkg`, unzip, and put the contents of its `tools/` folder in `~/.local/share/powershell/Modules/Pester/<v>/`. SecretManagement and SecretStore are not on nuget.org; tests stub `Get-Secret`, `Set-Secret` and `Get-SecretInfo`.
- The Dependabot CLI cannot run in cloud sessions: its image check needs `tuf-repo-cdn.sigstore.dev`, which the proxy blocks (#84).
- This repository is public, so the Windows PC queue does not run orders from its `Agentstatus`; local CI here runs in the cloud session only.

## Gotchas

- The Windows queue source is Solsem-Consulting/ClaudeQueue (`README.md`, `bin/`), readable only after `add_repo` (read), then `gh api repos/Solsem-Consulting/ClaudeQueue/contents/<path> -H 'Accept: application/vnd.github.raw'`. Its README is Norwegian and wins over `windows-pc.md` on conflict. `queue-identity.json` also holds app and installation IDs: copy only the login into docs.

- `docs/agent-regler.md` is public and read by every product repository by URL: never put secrets, internal addresses or session IDs in it. Same for the topic files in `docs/agent-regler/`.
- Since #59 the core links topic files by path for `curl`; keep the core path and the `status-round.sh` headings (`**Needs Windows PC**`, `**Windows PC result**`, `**Cross-repo issue request**`, `**YYYY-MM-DD – Needs Opus: …**`, `- Needs owner:`) word for word.
- The shared `AGENTS.md` block lives in the core; this repository's `AGENTS.md` carries it verbatim. Change both together.
- `tools/local-ci/` scripts run the `run:` blocks straight from the YAML; keep `${{ }}` out of `run:` (use `env:`), or the local step fails. `Test-LocalCiParity.ps1` fails when step names or inputs drift.
- Pester `Mock` does not reach commands called inside `LocalCi.psm1` (module scope); use the global stub functions in `tests/LocalCi.Tests.ps1` instead. It does reach scripts called with `&` (`lib/Set-LocalCiSecret.ps1`).
- `tests/LocalCi.Tests.ps1` clears `GITHUB_*`/`RUNNER_*` first; any new test must not depend on them.
- `release-evidence` runs in Git Bash on `windows-latest`: no `unzip` or `zip`, and jq ends lines with CRLF. Unpack with `extract_zip` from `platform.sh`; pipe jq into other tools with `jq -j` (#68). Its test fakes both on Linux, builds its archive with `Compress-Archive` when `zip` is missing, and on Windows downloads checksum-pinned jq 1.7.1 when jq is missing (the queue PC's Git Bash has no jq or zip; runners have jq).
- Windows queue: order only `pwsh -File tools/release-evidence-test.ps1` (via a served repo's `With:`), not `tools/local-ci/workflow-validation.ps1` (needs npm, actionlint and ShellCheck on Windows). The queue withholds any report matching `(?i)[a-z]:[\\/]+users[\\/]` (ClaudeQueue `Test-QueueReportText`), also when its Haiku reporter writes one itself: the wrapper strips every absolute path, and the order's `Report` must not ask about paths (#68).
- Dependabot errors are not readable by API: `actions/runs?event=dynamic` lists the update runs, but the check-run annotation only says "Dependabot encountered an error" and points at the Dependabot tab (owner only). No dynamic runs show after 2026-10-30, yet Dependabot opened PR #83 on 2026-12-25, so a missing run does not mean Dependabot stopped (#84).
- This clone is shallow: `git log -- <path>` misses older history; use `gh api "repos/.../commits?path=<path>"`.
- `main` has `protected: false` and no rulesets (checked 2026-12-01, #54), so no required checks block merging.

## Owner decisions

- 2027-01-01: results are written in one place and agents report through the coordinator (owner in coordinator chat, [#93](https://github.com/Solsem-Consulting/Solsem-Consulting-Workflows/issues/93)). Rule: `docs/agent-regler.md`, "Where results go".
- 2026-12-30: a local `tools/local-ci/` run is required before merge wherever the checks did not run on GitHub, for Dependabot PRs too (owner in coordinator session, [#89](https://github.com/Solsem-Consulting/Solsem-Consulting-Workflows/issues/89)). Replaces the decision of 2026-12-01 ([#54](https://github.com/Solsem-Consulting/Solsem-Consulting-Workflows/issues/54)).
- 2026-12-08: `docs/agent-regler.md` and its topic files are written in English; file paths stay as they are (owner in session, [#59](https://github.com/Solsem-Consulting/Solsem-Consulting-Workflows/issues/59)).
- 2026-12-18: PR screenshots are committed in the PR branch, never on a separate branch ([#75](https://github.com/Solsem-Consulting/Solsem-Consulting-Workflows/issues/75)); rule lives in `docs/agent-regler/hjelpebilder.md`.
- 2026-12-22: the `agent` label set by the owner is approval by itself; no "ja" comment is needed (owner in coordinator session). Rule and check: `docs/agent-regler.md`, "Approval comes from the owner".

## Open threads

- #81: `docs/contracts/solsem-exchange-v1.md` and samples are copied from private cvsmia at `ca3e2194` (synced in #94; only the introduction differs: private source paths and issue numbers removed, since this repo is public). cvsmia links here but keeps its own copy, which may change first: compare with `gh api .../contents` and blob SHAs, update the source commit in the introduction, and re-read every file for private data before pushing. Links from cvsmia and KaremoSuite were requested via cross-repo request in #35.

- #84: npm Dependabot job failed when opening its PR (`dependency_file_not_supported`, HTTP 400 "invalid or unauthorized changes") for `package.json`/lockfile under `.github/actions/validate-workflows`. The earlier summary text ("can't update vulnerable dependencies without a lockfile") was misleading. Package moved to `tools/workflow-validator`; the action reaches it via `$GITHUB_ACTION_PATH/../../../tools/workflow-validator`. That the `.github/` path was the cause is confirmed only when the first npm job after merge opens a PR.

- #78: `docs/dependabot.md` is the shared template. Sibling repos add their own `dependabot.yml` in their own issues; the table of existing files (read 2026-12-28 via `gh api .../contents/.github/dependabot.yml` after `add_repo` read) goes stale as they land. The template's YAML and `directories:` note are not run against Dependabot; the check is Insights > Dependency graph > Dependabot after a repo merges its file.

- #73: SecretStore runbook (`tools/local-ci/README.md`, Secrets) and `lib/Set-LocalCiSecret.ps1` are tested with stubs only; real SecretStore on the owner's PC, the `localstore` path and `Reset-SecretStore` prompts are not checked. `release-publish` `prerelease` input (default auto) first runs for real in the next cvsmia beta.

- #68: Windows queue PC ran `tools/release-evidence-test.ps1` on 2b5b044e (#72): 22 ok, 0 FAIL (2026-12-17, cvsmia #567). Real `windows-latest` run is still cvsmia's next `release-publish` on the #72 merge pin.

- #62: `windows-pc.md` not checked against Ops `docs/agenter.md` («Windows-PC»; private). The exact `Supersedes` line format is not spelled out in ClaudeQueue's README.

- #56: PC queue allows `pwsh -File tools/*.ps1`; whether that covers `tools/local-ci/*.ps1` is not checked.
