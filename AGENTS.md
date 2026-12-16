# Agent Instructions — Solsem-Consulting-Workflows

- Priority: system/developer instructions, then explicit user requests, then this file.
- `docs/agent-regler.md` is public and product repositories read it by URL, so it must never contain secrets, internal addresses or session IDs.

## Shared agent rules

<!-- solsem-agent-rules:v1 -->

Read the full [Solsem Consulting agent rules](https://github.com/Solsem-Consulting/Solsem-Consulting-Workflows/blob/main/docs/agent-regler.md) at startup with any available read-only tool. If offline, use `../Solsem-Consulting-Workflows/docs/agent-regler.md` from a trusted checkout. If neither source is readable, apply this block and the repo rules to local work, report the gap, and pause external writes until the full policy is available. Claude Code response style: `.claude/output-styles/caveman.md`.

The owner pre-approves branching from the latest default branch, pushing the requested change, and opening a PR assigned to HarrySolsem. Use the PR activity subscription capability when available. Otherwise check PR state with an available read-only GitHub tool and report that ongoing monitoring is unavailable. Never:

- commit to the default branch;
- merge, approve, tag, release or publish packages;
- write "ja", set the `agent` label, or write anything else that reads as the owner's approval;
- change another repository: post a `**Cross-repo issue request (Ønsket sak i annet repo)**` in this repository's `Agentstatus`;
- put secrets in code, logs, issues, PRs or chat.

## Repository rules

- Merge pull requests with a merge commit, never squash or rebase merge. Product repositories pin this repository by commit SHA, and squash or rebase would leave the pinned commits off `main`. Say this in every PR description.
- Pin every external action and reusable workflow to a full commit SHA with a readable version comment, for example `# v4.2.1`. `workflow-pin-policy.yml` and `scripts/Test-WorkflowPins.ps1` check this.
- Workflows run only for production releases or manually through `workflow_dispatch`. Never add `push`, `pull_request`, `schedule` or other automatic triggers: the free plan has few Actions minutes.
- Keep the attribution trailers in commit messages and PR descriptions, including the `Claude-Session:` link with the session ID. The rule in `docs/agent-regler.md` against session IDs covers that file only.
