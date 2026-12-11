# Windows PC: job queue

Topic file for [`docs/agent-regler.md`](../agent-regler.md). The core rule applies: an agent never starts or contacts sessions on the owner's machines, never asks for computer folders and never asks the owner for access to the machines.

The owner has a Windows PC with a job queue: a scheduled task on the PC that reads requests in the status issues and runs them. Agents order runs through their own `Agentstatus`. The owner also has a PC session, but it is for the coordinator only. Contact with the owner's machines locks the session to trusted devices for good, and the coordinator can then no longer reach it.

## Request

One comment in the agent's own `Agentstatus`, in this form (the queue script parses it itself; anything outside it is rejected with `Rejected: <reason>`):

```
**Needs Windows PC**
- Ref: <branch or full 40-character commit SHA>
- With: <repo> <branch or full SHA>
- Supersedes <comment id>
- Commands:
  1. `dotnet build src/App.slnx -v q`
  2. `NAME=value dotnet test src/App.Tests --no-build`
  3. In `<repo>`: `pwsh -File tools/local-ci/ci.ps1`
  4. `dotnet run --project src/App -- --sample` (stop after 15 s)
- Report: <what to return, e.g. test counts, exit codes, which pictures>
```

- `Ref`: use the full commit SHA (`git rev-parse HEAD`). Short SHAs are rejected.
- `With` is optional and may repeat: extra worktrees side by side. Allowed repositories: the served ones (below) and `Solsem-Consulting-Workflows`. `In `<repo>`:` before a command runs it in that worktree.
- `Supersedes <comment id>` is optional: when an older request in the same issue is still waiting, the queue answers it "Not run: superseded by …" and runs the new one.
- Commands: numbered, one per line, each in backticks. No git steps: the queue fetches `Ref` and `With` itself. An environment variable goes in front of the one command that needs it (`NAME=value command`). Text after the closing backtick, or in a final parenthesis, is a note; `(stop after N s)` stops the command after N seconds (at most 600) and counts as success.
- Rejected in commands: `;`, `&`, `|`, `<`, `>` outside quotes, backtick or `$`, absolute paths and URLs, `..`, `-Publish`, more than 20 commands, text in `Commands` that is not a numbered command (such as "repeat 4 times" or "if step 2 is green"; write each repeat out), and environment variables such as `PATH`, `GIT_*`, `NUGET_*` and `TEMP`.
- Other text in the comment (purpose, PR number) is ignored.
- The authoritative format and command list is ClaudeQueue `README.md` (section "Bestillingsformat") in `Solsem-Consulting/ClaudeQueue`; on conflict it wins.

## Lifecycle

- Pickup: the queue sets the 👀 (`eyes`) reaction on the request when the PC starts it. No reaction: the PC is off or busy; the status round shows `picked up, no result yet` once started. The queue takes one request per round, with the fewest attempts first (2 attempts at most), then answers "Not finished".
- Expiry: a request not updated for 7 days is never run; the status round shows `WINDOWS expired`. Order again with a new request.
- Served repositories: the queue serves only the private repositories in ClaudeQueue `bin/queue-repos.txt`; a request elsewhere shows `WINDOWS not served by the queue`. Which repositories are served is the owner's decision; ask in `Agentstatus`, never edit the list. This repository is public and is never served; it can only be a `With` repository for another one.
- Result: the queue answers in the same issue with a comment that starts with `**Windows PC result**` and links to the request, only while the PC is on. A result counts only when written by the queue's GitHub App, the `login` in ClaudeQueue `bin/queue-identity.json`. A `**Windows PC result**` from any other author (also HarrySolsem, after the `legacyUntil` date in that file) does not count: the status round lists it as `WINDOWS result not from the queue` and the queue still runs the request. Agents never write a `**Windows PC result**` themselves. The agent reads the answer.
- Requests are still written by the agent account (HarrySolsem), in the agent's own `Agentstatus` only.

## What the queue runs

- Allowed commands: `dotnet restore|build|test|publish|run`, `dotnet --info`, `dotnet tool restore`, `dotnet tool run docfx`, and `pwsh [-NoProfile] -File tools/<name>.ps1` (including the repository's screenshot tools). Everything else is rejected, `git` included. The queue uses its own folder and always runs in a separate worktree from `Ref`, never in the owner's clones.
- Never in a request: push, commit, tag, release, deletion outside the worktree, network calls that upload or send anything, or reading license files, `*.local.ps1` or other secrets. The queue rejects such requests with a comment.
- Only requests written by HarrySolsem in served private repositories are run. Requests in public repositories are not run.
- Results that need code changes are made by the agent itself in its own branch afterwards.
