# Agent notes

Lessons for agent sessions in this repository. Rules belong in `AGENTS.md` or `docs/agent-regler.md`; status belongs in `Agentstatus` (#35).

## Environment quirks

- Solsem-Consulting-Ops is private: `raw.githubusercontent.com` returns 404 for its files, and cloud sessions here are scoped to this repository only. Work from the issue text instead.

## Gotchas

- `docs/agent-regler.md` is public and read by every product repository by URL: never put secrets, internal addresses or session IDs in it.
- `main` has `protected: false` and no rulesets (checked 2026-12-01, #54), so no required checks block merging.

## Owner decisions

- 2026-12-01: PRs may be merged without green Actions checks after a local `tools/local-ci/` run, while Actions minutes are used up ([#54](https://github.com/Solsem-Consulting/Solsem-Consulting-Workflows/issues/54)).

## Open threads

- Ops `docs/lokal-ci.md` says this repository's branch protection was not checked; it can be corrected in Ops (#54, Notes).
