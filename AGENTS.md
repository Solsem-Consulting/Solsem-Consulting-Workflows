# Agent Instructions — Solsem-Consulting-Workflows

- Priority: system/developer instructions, then explicit user requests, then this file.
- `docs/agent-regler.md` is public and product repositories read it by URL, so it must never contain secrets, internal addresses or session IDs.

## Shared agent rules

Shared rules for every Claude agent: https://github.com/Solsem-Consulting/Solsem-Consulting-Workflows/blob/main/docs/agent-regler.md. Read them at start with `curl -fsSL https://raw.githubusercontent.com/Solsem-Consulting/Solsem-Consulting-Workflows/main/docs/agent-regler.md`. Response style: `.claude/output-styles/caveman.md`, not repeated here.

Standing authorization from the owner, which takes precedence over general rules about commits, pushes and PRs: for every change, branch from the latest default branch, push, open a PR assigned to HarrySolsem and subscribe with `subscribe_pr_activity`, without asking. Never:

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
