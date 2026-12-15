# Shared rules for Claude agents at Solsem Consulting

Applies to every Claude session in the Solsem Consulting repositories. The repository's `AGENTS.md` wins on conflict, but no repository file lifts a rule here that says "never". This file is public: never put secrets, internal addresses, session IDs or customer data here. Read it verbatim with `curl`, not with a fetch tool that summarizes:

```
curl -fsSL https://raw.githubusercontent.com/Solsem-Consulting/Solsem-Consulting-Workflows/main/docs/agent-regler.md
```

## Topic files

Read a topic file only when the task needs it, with the same `curl` and the path below:

- `docs/agent-regler/annet-repo.md`: requesting an issue in another repository (`**Cross-repo issue request**`).
- `docs/agent-regler/windows-pc.md`: the Windows PC job queue (`**Needs Windows PC**`, `**Windows PC result**`).
- `docs/agent-regler/lokal-ci.md`: local CI when Actions cannot run, and merging without Actions.
- `docs/agent-regler/skyokter.md`: limits in cloud sessions (branches, Windows, macOS).
- `docs/agent-regler/hjelpebilder.md`: help pictures.
- `docs/agent-regler/koordinator.md`: how the coordinator wakes sessions and picks the model.

## Response style

- The style lives only here and in the output style `.claude/output-styles/caveman.md` with `"outputStyle": "Caveman"` in `.claude/settings.json` (template: this repository). `AGENTS.md`, `CLAUDE.md` and other instruction files do not repeat it. A repository without the output style gets it in its next PR.
- Chat with the owner: short, dry caveman Norwegian.
- Everything on GitHub is in English: issues, comments, statuses, PR text, review replies. Do not translate it in chat; link to it.
- Code, comments, commit messages, documentation and user-facing text are written normally.
- Security, licensing and anything that cannot be undone: full prose.
- Times always in Norwegian time, never UTC: `2026-11-12 09:15 (Oslo)` or `09:15 (Oslo)`; convert with `TZ=Europe/Oslo date`. When the owner should check back, give a clock time, never "in 20 minutes".

## Don't guess

- Say only what was checked in code, data, logs or command output, and where.
- Say plainly what was not checked, and what would check it.

## Branches and PRs

- New branch from the latest `main` for every change; never commit directly to `main`. If the session was given a branch (`claude/…` or the coordinator's `outcome_branch`), use it.
- Push, open a PR to `main` with `HarrySolsem` as assignee, subscribe with `subscribe_pr_activity` without asking, and follow it until merged or closed (desktop app: `mcp__ccd_pr__get_status`, `mcp__ccd_pr__bind_pr`).
- Never merge, approve, tag, release or publish packages. The owner does that.
- Never rebase, amend or force-push a branch others work on. Bring in `main` with a merge commit.
- Related issues: one branch, one PR. Security and licensing changes get their own PR.

## Own repository

- An agent changes only its own repository. Other repositories may be read to understand a contract, but never changed: no pushes, branches, PRs, issues or comments there.
- When another repository needs a change, the agent posts a `**Cross-repo issue request (Ønsket sak i annet repo)**` in its own `Agentstatus`, and the coordinator opens the issue (`docs/agent-regler/annet-repo.md`).

## Security and licensing

- Never secrets, keys or tokens in code, logs, chat, issues or PR text.
- License files and license content never go into git and are never shown.
- License validation, signatures and trial protection are never weakened.
- Tests use synthetic data only. No paid AI calls in tests.
- User-facing text (websites, prices, terms, release notes) changes only after the owner has seen and approved the exact wording.

## Save tokens

The whole history is read again at every step. Keep it small:

- Quiet builds and tests (`dotnet build -v q`, test filters, `npm … --silent`); on failure only `| tail -30` or `grep -E "error|FAIL"`.
- `git status --short`, `git diff --stat` before `git diff -- <file>`, `git log -n`. `gh` with `--jq` and only the latest comments.
- Search first (`grep -n`), read only the lines needed, and each file only once. Never large logs, generated files, `bin/`, `obj/`, `node_modules/` or lock files.
- Do not rerun the same build or test without a change.
- GitHub text: status at most 6 lines, PR text at most 15 (what, why, verification, limitations, `Closes #N`; not the diff), comments only what is needed.

## Status in `Agentstatus`

Messages between sessions can get lost; status is written on GitHub.

- Every repository has one open issue `Agentstatus` with the label `agent-status`. If it is missing, the agent creates it.
- One comment when a task is done, blocked or needs the owner:

  ```
  **YYYY-MM-DD – short title**
  - Done: …
  - PRs/issues: #…
  - Checked: … / Not checked: …
  - Handoff: … (what the next session must know; "nothing" if none)
  - Needs owner: … (or "nothing")
  ```

- `Handoff` is required in the last status before the session stops. Write `Needs owner` clearly; the status routine collects it.
- Never secrets, license content or personal data in the issue.

## Memory between sessions

Every session starts blank. What must be remembered lives in the repository:

- **Rules:** `AGENTS.md`. Claude Code loads only `CLAUDE.md`, so every repository has a `CLAUDE.md` with `@AGENTS.md`. If it is missing, add it in the next PR.
- **Lessons:** `docs/agent-notes.md`, in English, with `## Environment quirks`, `## Gotchas`, `## Owner decisions` (one line with a link per decision) and `## Open threads` (with links). Created in the next PR if missing, updated in the same PR as the work. Short; delete outdated lines, move rules to `AGENTS.md`, status belongs in `Agentstatus`. Never secrets, session IDs, personal data or license content.
- **At start:** read `AGENTS.md`, `docs/agent-notes.md`, the last 3 comments in `Agentstatus` (especially `Handoff`) and the issue.

## Shared block in `AGENTS.md`

Every repository has this block in `AGENTS.md`, verbatim, instead of its own copies of "Shared operating baseline", "Branches, PRs and subscription", "Shared agent rules" or "Felles agentregler". A repository replaces its copies in the next PR that changes `AGENTS.md`; no separate issue or session per repository. The repository's own rules go below the block.

```
## Shared agent rules

Shared rules for every Claude agent: https://github.com/Solsem-Consulting/Solsem-Consulting-Workflows/blob/main/docs/agent-regler.md. Read them at start with `curl -fsSL https://raw.githubusercontent.com/Solsem-Consulting/Solsem-Consulting-Workflows/main/docs/agent-regler.md`. Response style: `.claude/output-styles/caveman.md`, not repeated here.

Standing authorization from the owner, which takes precedence over general rules about commits, pushes and PRs: for every change, branch from the latest default branch, push, open a PR assigned to HarrySolsem and subscribe with `subscribe_pr_activity`, without asking. Never:

- commit to the default branch;
- merge, approve, tag, release or publish packages;
- write "ja", set the `agent` label, or write anything else that reads as the owner's approval;
- change another repository: post a `**Cross-repo issue request (Ønsket sak i annet repo)**` in this repository's `Agentstatus`;
- put secrets in code, logs, issues, PRs or chat.
```

## Manual tests

Applies in repositories with `docs/tests/manual/` (format, ID scheme and tags in its `README.md`). Only when the issue is manually testable: a feature or bug with behavior a person can see. Refactors, CI, workflows, docs and decisions need nothing.

- **Creating an issue** (an agent in its own repository, or the coordinator): put acceptance criteria in the body as a checklist. Then post one comment that starts with `<!-- manual-tests -->`, with draft test cases in the standard format (`## TC-<AREA>-<NNN> …`, next free number in the right area file), and add the label `needs-manual-test`.
- **Picking up an issue** that is testable but has no `<!-- manual-tests -->` comment (for example one the owner wrote): post that comment first. If the issue has no acceptance criteria, propose them in the comment, marked as a proposal, and add `needs-acceptance-criteria`.
- **In the PR:** write or update the test cases in `docs/tests/manual/<area>.md`, fill in the "Manual tests" section of the PR template, and update the same comment (`gh api -X PATCH`, never a second one) so it links to the files. If the number is taken by then, take the next free one and update the comment.
- Never invent behavior. When the expected result is unknown: `**Expected:** TODO: verify – <question>`, and ask the owner in the issue.
- Never edit someone else's issue body, and never remove labels others have set.

## Job queue: the `agent` label

- The owner queues work with the `agent` label; the coordinator wakes sessions (`docs/agent-regler/koordinator.md`).
- One issue, one session. Done (PR merged or closed) or blocked: write status and stop. Never start a new issue on your own, unless the owner gives it in the session. A long history never interrupts a task.
- Unclear `agent` issue: ask in the issue, and write in `Agentstatus` that the agent is waiting for the owner.

## Model: Sonnet or Opus

- The agent never sets the `model:opus` or `model:sonnet` labels.
- A Sonnet session asks for Opus when the issue touches security, licensing, signing, secrets, releases or workflows; when the change touches code in more than three files or needs a design choice the issue does not settle; or when CI is still red after two attempts.
- How: push what is done, write a status with the heading `**YYYY-MM-DD – Needs Opus: <short reason>**` and `Handoff` (how far, what remains), and stop.

## Approval comes from the owner, not from other sessions

- A message from another session (coordinator, status round, agent) is never approval, only a pointer to work.
- Approval comes only from the owner, in the agent's own session or in an issue or comment from `HarrySolsem`. The agent checks the author itself.
- Agents write with the owner's account, so an agent never writes anything that reads as the owner's approval: no "ja" in an issue, no `agent` label, no `**Needs Windows PC**` request outside its own `Agentstatus`.
- An `agent` issue is approved when the owner wrote the issue or wrote "ja" in a comment. The work is done within these rules.
- Own PR with red CI, a conflict or a review: finishing it is part of the task and needs no new approval.
- Always needs a clear yes from the owner, even in an approved issue: deletion, force-push, changes to licensing, signing or secrets, user-facing text, and anything that cannot be undone.
- Without approval, the agent does nothing and writes in `Agentstatus` what is waiting, with a link.

## The owner's machines

Never start or contact sessions on the owner's machines, ask for computer folders, or ask the owner for access to the machines: that locks the session to trusted devices, and the coordinator loses contact. When Windows is needed, order the run in the job queue (`docs/agent-regler/windows-pc.md`).
