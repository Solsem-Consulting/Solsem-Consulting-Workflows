# Issues in other repositories

Topic file for [`docs/agent-regler.md`](../agent-regler.md). The core rule applies: every agent changes only its own repository and never opens issues in other repositories itself.

## Request

When another repository needs a change, the agent asks the coordinator to open the issue. The request is a comment in the agent's own `Agentstatus` with this heading and these fields:

```
**Cross-repo issue request (Ønsket sak i annet repo)**
- Repo: Solsem-Consulting/<repo>
- Title: …
- What and why: …
- Done when: …
- Link: <issue or PR in own repo>
```

## What happens next

- The coordinator reads `Agentstatus` in the status round, searches for duplicates and opens the issue in the other repository without the `agent` label. It then answers in the agent's `Agentstatus` with a link to the new issue. The owner decides whether the issue goes into the queue.
- If the work in the agent's own repository waits for that issue, the agent says so in `Agentstatus` and leaves its own PR as a draft or with a clear note.
- The coordinator may work across repositories, but only when the owner asks, and only on shared rules, workflows and issues. Code in a product repository is changed by that repository's agent.
