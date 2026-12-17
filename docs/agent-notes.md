# Agent notes

Lessons for agent sessions in this repository. Rules belong in `AGENTS.md` or `docs/agent-regler.md`; status belongs in `Agentstatus` (#35).

## Environment quirks

- Solsem-Consulting-Ops is private: `raw.githubusercontent.com` returns 404 for its files, and cloud sessions here are scoped to this repository only. Work from the issue text instead; the coordinator can send the needed excerpt (it did for #56).
- Cloud sessions lack ShellCheck: `apt-get install -y shellcheck` before `tools/local-ci/workflow-validation.ps1`. actionlint, Syft and cosign are downloaded by the scripts.
- This repository is public, so the Windows PC queue does not run orders from its `Agentstatus`; local CI here runs in the cloud session only.

## Gotchas

- The Windows queue source is Solsem-Consulting/ClaudeQueue (`README.md`, `bin/`), readable only after `add_repo` (read), then `gh api repos/Solsem-Consulting/ClaudeQueue/contents/<path> -H 'Accept: application/vnd.github.raw'`. Its README is Norwegian and wins over `windows-pc.md` on conflict. `queue-identity.json` also holds app and installation IDs: copy only the login into docs.

- `docs/agent-regler.md` is public and read by every product repository by URL: never put secrets, internal addresses or session IDs in it. Same for the topic files in `docs/agent-regler/`.
- Since #59 the core links topic files by path for `curl`; keep the core path and the `status-round.sh` headings (`**Needs Windows PC**`, `**Windows PC result**`, `**Cross-repo issue request**`, `**YYYY-MM-DD – Needs Opus: …**`, `- Needs owner:`) word for word.
- The shared `AGENTS.md` block lives in the core; this repository's `AGENTS.md` carries it verbatim. Change both together.
- `tools/local-ci/` scripts run the `run:` blocks straight from the YAML; keep `${{ }}` out of `run:` (use `env:`), or the local step fails. `Test-LocalCiParity.ps1` fails when step names or inputs drift.
- `tests/LocalCi.Tests.ps1` clears `GITHUB_*`/`RUNNER_*` first; any new test must not depend on them.
- `release-evidence` runs in Git Bash on `windows-latest`: no `unzip` or `zip`, and jq ends lines with CRLF. Unpack with `extract_zip` from `platform.sh`; pipe jq into other tools with `jq -j` (#68). Its test fakes both on Linux; nothing here runs it on Windows.
- `main` has `protected: false` and no rulesets (checked 2026-12-01, #54), so no required checks block merging.

## Owner decisions

- 2026-12-01: PRs may be merged without green Actions checks after a local `tools/local-ci/` run, while Actions minutes are used up ([#54](https://github.com/Solsem-Consulting/Solsem-Consulting-Workflows/issues/54)).
- 2026-12-08: `docs/agent-regler.md` and its topic files are written in English; file paths stay as they are (owner in session, [#59](https://github.com/Solsem-Consulting/Solsem-Consulting-Workflows/issues/59)).

## Open threads

- #68: the Windows fix is tested on Linux only (no-unzip PATH, CRLF jq shim); the first real Windows run is cvsmia's next `release-publish` on the new pin.

- #62: `windows-pc.md` not checked against Ops `docs/agenter.md` («Windows-PC»; private, unreadable here). The exact `Supersedes` line format is not spelled out in ClaudeQueue's README.

- Ops `docs/lokal-ci.md` says this repository's branch protection was not checked; it can be corrected in Ops (#54, Notes).
- #56: PC queue allows `pwsh -File tools/*.ps1`; whether that covers `tools/local-ci/*.ps1` is not checked.
