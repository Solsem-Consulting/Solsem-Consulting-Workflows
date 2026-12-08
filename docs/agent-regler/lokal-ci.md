# Local CI when Actions cannot run

Topic file for [`docs/agent-regler.md`](../agent-regler.md).

The job map (which scripts cover which workflows) is in [`docs/lokal-ci.md` in Solsem-Consulting-Ops](https://github.com/Solsem-Consulting/Solsem-Consulting-Ops/blob/main/docs/lokal-ci.md). It is not copied here.

- When GitHub Actions cannot run (for example because the minutes are used up), the agent runs the repository's scripts in `tools/local-ci/` instead: in the cloud session, or through the [Windows PC job queue](windows-pc.md) for what needs Windows.
- Scripts and workflows are kept in step. When a workflow changes, the matching script changes in the same PR, and the other way round (`docs/lokal-ci.md`, section "Saker").

## Merging without Actions

Owner decision 2026-12-01. Applies while the Actions minutes are used up.

- A PR may be merged without green GitHub checks once the local run is done.
- The PR's `## Verification` lists the `tools/local-ci/` scripts that ran, the full commit SHA, where they ran (cloud session or the PC queue) and the result. What did not run is listed with a reason (for example macOS).
- If new commits arrive after the run, the scripts run again on the new commit.
- Agents still never merge. The owner merges.
- The rule lapses when the minutes are back. Green Actions checks then apply again.
