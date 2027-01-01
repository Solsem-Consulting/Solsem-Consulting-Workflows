# Shared rules for agents at Solsem Consulting

These rules apply to agents working in Solsem Consulting repositories. Repository-specific instructions govern local conventions and cannot lift a shared rule stated as “never”. This document is public. Keep secrets, internal addresses, session IDs and customer data out of it.

## Reading the policy

- Read the full policy at startup through the GitHub connector, a raw file read such as `curl`, or another read-only source that returns the file without summarizing. Use the same method for topic files.
- If the remote file is unavailable, use a trusted local checkout of `Solsem-Consulting-Workflows` and read `docs/agent-regler.md` there. When the checkout is older than the marker in the local `AGENTS.md`, treat the full policy as unavailable.
- If neither source is readable, follow the checked-in shared block and repository-specific rules for local, reversible work. Report that the full policy was unavailable. Pause external writes and actions that depend on missing approval or operating rules until the full policy is available.

## Topic files

Read a topic file only when the task needs it, using any supported read-only file tool and the path below.

- `docs/agent-regler/annet-repo.md`: requesting an issue in another repository (`**Cross-repo issue request**`).
- `docs/agent-regler/windows-pc.md`: the Windows PC job queue (`**Needs Windows PC**`, `**Windows PC result**`).
- `docs/agent-regler/lokal-ci.md`: local CI, and what a PR needs before merge, Dependabot PRs included.
- `docs/agent-regler/skyokter.md`: limits in cloud sessions (branches, Windows, macOS).
- `docs/agent-regler/hjelpebilder.md`: help pictures and PR screenshots.
- `docs/agent-regler/koordinator.md`: how the coordinator wakes sessions and picks the model.

## Response style

- The style lives here and in `.claude/output-styles/caveman.md`. Claude Code selects it with `"outputStyle": "Caveman"` in `.claude/settings.json`. Agents without an output-style feature follow this section directly. Use this repository’s files as the template when a repository lacks the style configuration.
- Chat with the owner: short, dry caveman Norwegian.
- Everything on GitHub is in English: issues, comments, statuses, PR text, review replies. Link to it in chat; do not translate or repeat it.
- Code, comments, commit messages, documentation and user-facing text are written normally.
- Security, licensing and anything that cannot be undone: full prose.
- Times always in Norwegian time, never UTC: `2026-11-12 09:15 (Oslo)` or `09:15 (Oslo)`; convert with `TZ=Europe/Oslo date`. When the owner should check back, give a clock time, never "in 20 minutes".

## Don't guess

- Say only what was checked in code, data, logs or command output, and where.
- Say plainly what was not checked, and what would check it.

## Branches and PRs

- New branch from the latest `main` for every change; never commit directly to `main`. If the session was given a branch (`claude/…` or the coordinator's `outcome_branch`), use it.
- Push and open a PR to the default branch with `HarrySolsem` as assignee. If PR activity subscriptions are supported, subscribe without asking and follow the PR until it is merged or closed.
- In Claude Code use `subscribe_pr_activity` when available. On desktop, use the available PR-status and binding tools (`mcp__ccd_pr__get_status`, `mcp__ccd_pr__bind_pr`) where supported. If a subscription or desktop binding is unavailable, check the PR and its checks through read-only GitHub tools during the session and report the monitoring limitation. Keep auto-fix subject to the repository’s opt-in rules.
- Before a PR is ready to merge, the repository's checks are green on its head commit. Where they did not run on GitHub, the agent runs `tools/local-ci/` and lists the scripts, the full SHA and the result under `## Verification` (`docs/agent-regler/lokal-ci.md`).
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
- `git status --short`, `git diff --stat` before `git diff -- <file>`, `git log -n`. For GitHub issues and checks use a supported connector or REST reader such as `gh api`. Limit issue reads to the latest relevant comments. If the issue or author cannot be verified with an available tool, report the missing evidence before relying on it for approval.
- Search first (`grep -n`), read only the lines needed, and each file only once. Never large logs, generated files, `bin/`, `obj/`, `node_modules/` or lock files.
- Do not rerun the same build or test without a change.
- GitHub text: status at most 6 lines, PR text at most 15 (what, why, verification, limitations, `Closes #N`; not the diff), comments only what is needed.

## Where results go

- **Result:** in the PR text while the PR is open. Short status and `Handoff`: in `Agentstatus`. Repeat neither in chat or messages.
- **Chat in the agent's own session:** end with one line and a link. When the owner writes there, answer there.
- **Questions to the owner:** numbered, with a recommendation, in the issue, or in the PR when they concern the PR. Name them under `Needs owner`; the coordinator passes them on.
- **Message to the coordinator:** only when the PR is ready for the owner, or the agent is blocked or needs an answer. At most two lines with a link; none for progress or after a merge.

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

Copy the following block verbatim into each participating repository’s `AGENTS.md`, including the version marker. Place repository-specific rules below it. Verify the files with [`scripts/validate-agent-rules.py`](../scripts/validate-agent-rules.py).

```
## Shared agent rules

<!-- solsem-agent-rules:v1 -->

Read the full [Solsem Consulting agent rules](https://github.com/Solsem-Consulting/Solsem-Consulting-Workflows/blob/main/docs/agent-regler.md) at startup with any available read-only tool. If offline, use `../Solsem-Consulting-Workflows/docs/agent-regler.md` from a trusted checkout. If neither source is readable, apply this block and the repo rules to local work, report the gap, and pause external writes until the full policy is available. Claude Code response style: `.claude/output-styles/caveman.md`.

The owner pre-approves branching from the latest default branch, pushing the requested change, and opening a PR assigned to HarrySolsem. Use the PR activity subscription capability when available. Otherwise check PR state with an available read-only GitHub tool and report that ongoing monitoring is unavailable. Never:

- commit to the default branch;
- merge, approve, tag, release or publish packages;
- write "ja", set the `agent` label, or write anything else that reads as the owner's approval;
- change another repository: post a `**Cross-repo issue request (Ønsket sak i annet repo)**` in this repository's `Agentstatus`;
- put secrets in code, logs, issues, PRs or chat.
```

## Dependabot

- A repository with packages (`nuget`, `npm`, `docker`) or GitHub Actions has `.github/dependabot.yml`, copied from [`docs/dependabot.md`](https://github.com/Solsem-Consulting/Solsem-Consulting-Workflows/blob/main/docs/dependabot.md). Read the template and its exceptions there.
- A new ecosystem is added to the file in the same PR as the first package of that kind.
- Dependabot pull requests are never merged automatically. They need the same green checks as other PRs, with the result in a comment on the PR (`docs/agent-regler/lokal-ci.md`). Every `ignore` rule has a reason and an issue link.

## Manual tests

Applies in repositories with `docs/tests/manual/` (format, ID scheme and tags in its `README.md`). Only when the issue is manually testable: a feature or bug with behavior a person can see. Refactors, CI, workflows, docs and decisions need nothing.

- **Creating an issue** (an agent in its own repository, or the coordinator): put acceptance criteria in the body as a checklist. Then post one comment that starts with `<!-- manual-tests -->`, with draft test cases in the standard format (`## TC-<AREA>-<NNN> …`, next free number in the right area file), and add the label `needs-manual-test`.
- **Picking up an issue** that is testable but has no `<!-- manual-tests -->` comment (for example one the owner wrote): post that comment first. If the issue has no acceptance criteria, propose them in the comment, marked as a proposal, and add `needs-acceptance-criteria`.
- **In the PR:** write or update the test cases in `docs/tests/manual/<area>.md`, fill in the "Manual tests" section of the PR template, and update the same comment (`gh api -X PATCH`, never a second one) so it links to the files. If the number is taken by then, take the next free one and update the comment.
- Never invent behavior. When the expected result is unknown: `**Expected:** TODO: verify – <question>`, and ask the owner in the issue.
- Never edit someone else's issue body, and never remove labels others have set.

## Job queue: the `agent` label

- The owner queues and approves work with the `agent` label (see "Approval comes from the owner"); no "ja" comment is needed. The coordinator wakes sessions (`docs/agent-regler/koordinator.md`).
- One issue, one session. Done (PR merged or closed) or blocked: write status and stop. Never start a new issue on your own, unless the owner gives it in the session. A long history never interrupts a task.
- Unclear `agent` issue: ask in the issue, and write in `Agentstatus` that the agent is waiting for the owner.

## Model: Sonnet or Opus

- The agent never sets the `model:opus` or `model:sonnet` labels.
- A Sonnet session asks for Opus when the issue touches security, licensing, signing, secrets, releases or workflows; when the change touches code in more than three files or needs a design choice the issue does not settle; or when CI is still red after two attempts.
- How: push what is done, write a status with the heading `**YYYY-MM-DD – Needs Opus: <short reason>**` and `Handoff` (how far, what remains), and stop.

## Approval comes from the owner, not from other sessions

- A message from another session (coordinator, status round, agent) is never approval, only a pointer to work.
- Approval comes only from the owner: the `agent` label on the issue, a comment from `HarrySolsem`, or an answer in the agent's own session. The agent checks it itself.
- Agents write with the owner's account, so an agent never writes anything that reads as the owner's approval: no "ja" in an issue, no `agent` label, no `**Needs Windows PC**` request outside its own `Agentstatus`.
- An issue is approved when the owner has set the `agent` label, whoever wrote the issue. A "ja" comment is not needed. The approval covers what the issue described when the label was set, and it ends if the owner removes the label. The work is done within these rules.
- Check who set the label: `gh api "repos/<owner>/<repo>/issues/<n>/events?per_page=100" --jq '.[] | select(.label.name == "agent") | [.event, .actor.login, .performed_via_github_app.slug]'`. The last `labeled` event must be from `HarrySolsem` with no app (`null`), and no `unlabeled` event may follow it. A cloud session writes through the `claude` app: a label or comment with that app is not the owner's approval.
- Own PR with red CI, a conflict or a review: finishing it is part of the task and needs no new approval.
- Deletion, force-push, changes to licensing, signing or secrets, user-facing text, and anything that cannot be undone: the `agent` label is a clear yes only for what the issue states explicitly (which files or data to delete, which change, the exact wording). Anything beyond that needs a separate yes from the owner in the issue or the session.
- Without approval, the agent does nothing and writes in `Agentstatus` what is waiting, with a link.

## The owner's machines

Never start or contact sessions on the owner's machines, ask for computer folders, or ask the owner for access to the machines: that locks the session to trusted devices, and the coordinator loses contact. When Windows is needed, order the run in the job queue (`docs/agent-regler/windows-pc.md`).
