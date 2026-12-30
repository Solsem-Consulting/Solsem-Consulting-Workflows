# Local CI and the check before merge

Topic file for [`docs/agent-regler.md`](../agent-regler.md).

[`docs/lokal-ci.md` in Solsem-Consulting-Ops](https://github.com/Solsem-Consulting/Solsem-Consulting-Ops/blob/main/docs/lokal-ci.md) (private) holds the convention, how secrets are fetched and who runs what: agents run build, test, lint and validation; only the owner deploys, publishes, signs, deletes or runs scripts that use secrets. It has no list of workflows or scripts; read the scripts from `tools/local-ci/` in each repository.

- When a workflow does not run on GitHub (it is disabled, Actions is off, or the minutes are used up), the agent runs the repository's scripts in `tools/local-ci/` instead: in the cloud session, or through the [Windows PC job queue](windows-pc.md) for what needs Windows.
- Scripts and workflows are kept in step. When a workflow changes, the matching script changes in the same PR, and the other way round (`docs/lokal-ci.md`, section "Saker").

## Before a PR is merged

Owner decision 2026-12-30 ([#89](https://github.com/Solsem-Consulting/Solsem-Consulting-Workflows/issues/89)). It replaces the one from 2026-12-01, which applied only while the Actions minutes were used up.

- The repository's checks must be green on the PR's head commit. If a check ran on GitHub, that result counts. If it did not, the local run counts, whatever the reason.
- See what ran on GitHub (no output means nothing did):

  ```bash
  gh api "repos/<owner>/<repo>/commits/<head SHA>/check-runs" --jq '.check_runs[] | "\(.name): \(.conclusion // .status)"'
  ```

- The repository's `AGENTS.md` says which checks a change needs. If it does not, run the `tools/local-ci/` scripts for the workflows that build, test or lint. A repository without workflows uses the verification commands in its `AGENTS.md`.
- A check that ran on GitHub and failed is not replaced by a local run. A job that never started (minutes used up, or stuck in the queue) counts as not run.
- The PR's `## Verification` lists the scripts that ran, the full commit SHA, where they ran (cloud session or the PC queue) and the result. What did not run is listed with a reason (for example macOS).
- If new commits arrive after the run, the scripts run again on the new commit.
- A PR that changes only documentation (`*.md`, `docs/`, `.claude/`) needs no local CI run, only the documentation checks the repository has.
- Agents still never merge. The owner merges.

## Dependabot PRs

The same requirement applies, but no agent has written the PR, so nobody has run the checks.

- The repository's agent runs them on the PR's head commit when the owner or the coordinator asks for it, and writes the result in a comment on the PR: the scripts, the full SHA, where they ran, the result and what did not run. Until that comment is there, the PR is not ready to merge.
- A PR that updates a Docker image also needs a `docker build` of each Dockerfile it changes.
- Major updates of test frameworks, SDKs and base images are checked and merged one at a time.
- The agent does not push to the Dependabot branch. If the update needs a code change, the agent makes its own PR with the update and the change, and links to the Dependabot PR.
