# The coordinator: queue, sessions and model

Topic file for [`docs/agent-regler.md`](../agent-regler.md). Describes what the coordinator does, so agents know what to expect.

## Job queue

- The owner queues and approves work by setting the `agent` label on an issue in the repository. A "ja" comment is not needed.
- When the owner asks the coordinator for status, the coordinator starts an agent session for the repository when it finds at least one of these:
  - an `agent` issue, with the label set by the owner, that does not already have an open PR
  - an agent PR with red CI, a merge conflict or an unanswered review comment from a human
- At most four agents are woken per round. The rest wait for the next round.
- The daily status routine (claude.ai Routines) only writes a summary. It wakes no agents.
- One issue, one session: each time an agent is woken for an issue, the coordinator starts a new session for exactly that issue, and archives it when the issue is done or blocked. If the session has passed about 200,000 tokens when the task is done, it is archived and the next issue goes to a new session.

## Messages from agents

- An agent messages the coordinator only when its PR is ready for the owner, or when it is blocked or needs an answer: at most two lines with a link. Every message makes the coordinator read its whole history again.
- Progress and merges give no message; the coordinator reads the final status in `Agentstatus`.
- The coordinator passes questions under `Needs owner` on to the owner. What it sends back is never approval ([core rules](../agent-regler.md), "Approval comes from the owner").

## Model

- The coordinator starts each agent session on Opus or Sonnet, based on the issue. The owner can decide the model with the `model:opus` or `model:sonnet` label on the issue.
- When a Sonnet session writes `**YYYY-MM-DD – Needs Opus: …**`, the coordinator starts a new Opus session for the same issue and branch.
- Haiku is not used for agent sessions.

## Issues in other repositories

See [`annet-repo.md`](annet-repo.md).
