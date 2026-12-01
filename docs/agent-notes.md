# Agent notes

Lessons for agent sessions in this repository. Rules belong in `AGENTS.md` or `docs/agent-regler.md`; status belongs in `Agentstatus` (#35).

## Environment quirks

- Solsem-Consulting-Ops is private: `raw.githubusercontent.com` returns 404 for its files, and cloud sessions here are scoped to this repository only. Work from the issue text instead.
- Cloud sessions lack ShellCheck: `apt-get install -y shellcheck` before `tools/local-ci/workflow-validation.ps1`. actionlint, Syft and cosign are downloaded by the scripts.
- This repository is public, so the Windows PC queue does not run orders from its `Agentstatus`; local CI here runs in the cloud session only.

## Gotchas

- `docs/agent-regler.md` is public and read by every product repository by URL: never put secrets, internal addresses or session IDs in it.
- `tools/local-ci/` scripts run the `run:` blocks straight from the YAML; keep `${{ }}` out of `run:` (use `env:`), or the local step fails. `Test-LocalCiParity.ps1` fails when step names or inputs drift.
- `tests/LocalCi.Tests.ps1` clears `GITHUB_*`/`RUNNER_*` first; any new test must not depend on them.
- `main` has `protected: false` and no rulesets (checked 2026-12-01, #54), so no required checks block merging.

## Owner decisions

- 2026-12-01: PRs may be merged without green Actions checks after a local `tools/local-ci/` run, while Actions minutes are used up ([#54](https://github.com/Solsem-Consulting/Solsem-Consulting-Workflows/issues/54)).

## Open threads

- Ops `docs/lokal-ci.md` says this repository's branch protection was not checked; it can be corrected in Ops (#54, Notes).
- #56: script names in `tools/local-ci/` follow the workflow file base names; not checked against the job map in Ops `docs/lokal-ci.md` (private). PC queue allows `pwsh -File tools/*.ps1`; whether that covers `tools/local-ci/*.ps1` is not checked.
