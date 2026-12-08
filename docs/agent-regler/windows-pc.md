# Windows PC: job queue

Topic file for [`docs/agent-regler.md`](../agent-regler.md). The core rule applies: an agent never starts or contacts sessions on the owner's machines, never asks for computer folders and never asks the owner for access to the machines.

The owner has a Windows PC with a job queue: a scheduled task on the PC that reads requests in the status issues and runs them. Agents order runs through their own `Agentstatus`. The owner also has a PC session, but it is for the coordinator only. Contact with the owner's machines locks the session to trusted devices for good, and the coordinator can then no longer reach it.

## Request

One comment in the agent's own `Agentstatus`, in this form:

```
**Needs Windows PC**
- Ref: <branch or full commit SHA>
- Commands:
  1. <command>
  2. <command>
- Report: <what to return, e.g. test counts, exit codes, which pictures>
```

- Use the full commit SHA (`git rev-parse HEAD`) as `Ref`.
- The job queue checks the status issues regularly, runs the request and answers in the same issue with a comment that starts with `**Windows PC result**` and links to the request. This happens only while the PC is on. The agent reads the answer.

## What the queue runs

- Allowed commands: `git clone` (only into the queue's own folder, and only `https://github.com/Solsem-Consulting/<repo>`), `git fetch`, `git worktree`, `dotnet restore/build/test/publish/run`, `dotnet tool run docfx`, `pwsh -File tools/*.ps1` and the repository's screenshot tools. The queue uses its own clones in its own folder and always runs in a separate worktree from `Ref`, never in the owner's clones.
- Never in a request: push, commit, tag, release, deletion outside the worktree, network calls that upload or send anything, or reading license files, `*.local.ps1` or other secrets. The job queue rejects such requests with a comment.
- Only requests written by HarrySolsem in private repositories are run. Requests in public repositories are not run.
- Results that need code changes are made by the agent itself in its own branch afterwards.
