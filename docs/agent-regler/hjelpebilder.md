# Help pictures and PR screenshots

Topic file for [`docs/agent-regler.md`](../agent-regler.md).

- When a change alters what an existing help picture shows, retake the picture in both languages in the same PR, without asking.
- Pictures that cannot be taken are named in the PR and in the status issue.
- Pictures that need Windows are ordered in the [Windows PC job queue](windows-pc.md).

## Screenshots in a PR

- Screenshots that show a PR's change (before/after) are committed in the PR's own branch, under `docs/screenshots/pr-<number>/` or another `docs/` path the repository already uses. Link them from the PR with a path that still works after the merge, for example a repository-relative path or a link to the merge target.
- Never store screenshots on a separate branch made only for them, and never link a PR to a branch that will be deleted: branch cleanup breaks the pictures.
- A repository where `docs/` is uploaded as site content names a path outside the upload in its `AGENTS.md`; use that path instead.
