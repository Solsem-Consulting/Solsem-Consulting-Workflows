# Dependabot template

GitHub reads Dependabot's setup from `.github/dependabot.yml` in each repository, so it cannot be set once for the organization. This template keeps the files alike. Copy it, delete the ecosystems the repository does not use, and set `directory` for each one.

Dependabot is not a workflow, so the rule against automatic workflow triggers still stands. Its pull requests can start CI in repositories with a `pull_request` trigger. That is why the defaults are monthly and grouped.

## Defaults

- Schedule: monthly.
- Assignee: `HarrySolsem`.
- Minor and patch updates are grouped into one pull request per ecosystem. Majors are not in the group, so each major is its own pull request.
- At most 5 open Dependabot pull requests per ecosystem (`open-pull-requests-limit: 5`).
- No automatic merge: do not add a workflow, auto-merge setting or other automation that merges Dependabot pull requests. The owner merges, after the checks are green on the pull request's head commit ([`lokal-ci.md`](agent-regler/lokal-ci.md), "Dependabot PRs").
- Ecosystems: `nuget`, `github-actions`, `npm`, `docker` and `docker-compose`, each only where the repository has it. Other ecosystems need their own reason and an owner decision.

## Template

```yaml
version: 2

# Monthly and grouped per ecosystem: every Dependabot pull request can run CI.
# Delete the ecosystems this repository does not use. Set `directory` per ecosystem.

updates:
  # .NET packages (Directory.Packages.props, *.csproj) and dotnet tools.
  # Point at the folders that hold the projects (see Notes).
  - package-ecosystem: nuget
    assignees:
      - "HarrySolsem"
    directory: /
    schedule:
      interval: monthly
    open-pull-requests-limit: 5
    groups:
      nuget-minor-and-patch:
        patterns: ["*"]
        update-types: [minor, patch]

  # GitHub Actions pinned to commit SHAs with the version in a comment; Dependabot updates both.
  # "/" covers .github/workflows only; list composite actions with `uses:` steps too (see Notes).
  - package-ecosystem: github-actions
    assignees:
      - "HarrySolsem"
    directory: /
    schedule:
      interval: monthly
    open-pull-requests-limit: 5
    groups:
      actions-minor-and-patch:
        patterns: ["*"]
        update-types: [minor, patch]

  # One entry per folder with a package.json.
  - package-ecosystem: npm
    assignees:
      - "HarrySolsem"
    directory: /
    schedule:
      interval: monthly
    open-pull-requests-limit: 5
    groups:
      npm-minor-and-patch:
        patterns: ["*"]
        update-types: [minor, patch]

  # Base images in Dockerfiles (FROM lines, including tag and digest pins).
  # Images in Compose files need a docker-compose entry of their own (see Notes).
  - package-ecosystem: docker
    assignees:
      - "HarrySolsem"
    directory: /
    schedule:
      interval: monthly
    open-pull-requests-limit: 5
    groups:
      docker-minor-and-patch:
        patterns: ["*"]
        update-types: [minor, patch]
```

Notes:

- A repository with several project folders adds one entry per folder for `npm` and `docker`. Alternatively use `directories:` with a list, which keeps one group and one pull request across the folders.
- `github-actions` with `directory: /` reads the workflows in `.github/workflows` only. It does not cover composite actions in `.github/actions/*`. When a composite action has `uses:` steps, add its folder, for example `directories: ["/", "/.github/actions/setup-dotnet"]` (KaremoSuite).
- `nuget` must point at the folders that hold the projects (`*.csproj`, `Directory.Packages.props`). When the projects sit in subfolders, list them, for example `directories: ["/", "/src/Karemo/*"]` (KaremoSuite: the root holds `dotnet-tools.json`, the projects are under `src/Karemo`).
- `docker` reads Dockerfiles only. Images in Compose files (`compose.yaml`, `docker-compose.yml`) need their own entry with `package-ecosystem: docker-compose`, set up like the `docker` entry.
- Keep `npm` manifests outside `.github/`. In this repository Dependabot updated `package.json` and `package-lock.json` under `.github/actions/validate-workflows`, but opening the pull request failed with `dependency_file_not_supported` (HTTP 400, "The request contains invalid or unauthorized changes"); the package moved to `tools/workflow-validator` (issue #84). The composite action keeps only its `action.yml` there.
- Packages from a private feed, such as GitHub Packages, need a `registries:` entry with a token stored as a Dependabot secret, and the ecosystem entry must name the registry (cvsmia). Never put the token in the file.
- Dependabot's default limit is 5 when `open-pull-requests-limit` is missing; the template sets it explicitly so the file shows the rule.
- Labels are optional. If a repository uses one, keep it the same across its ecosystems.

## Exceptions

A package that must not move gets an `ignore` rule. Every `ignore` rule has:

- a comment above it that says why, and
- a link or number of the issue that removes the rule (`issue #123`, or a full URL for another repository).

Without both, the rule does not belong in the file. Prefer ignoring only `version-update:semver-major` so minor and patch updates keep flowing.

```yaml
    ignore:
      # xunit.v3 4.x breaks the headless test runner on the current SDK. Remove when fixed (issue #387).
      - dependency-name: "xunit.v3"
        update-types: ["version-update:semver-major"]
```

### .NET: packages that follow the target framework

For .NET projects these packages stay on the major version of the target framework (for .NET 10: `10.x`). A mix of majors does not restore. Add them to the `nuget` entry and move them together in one change when the solution moves to the next .NET major:

```yaml
    ignore:
      # These packages follow the target framework major (.NET <N>). Move them together with it (issue #<n>).
      - dependency-name: "Microsoft.AspNetCore.*"
        update-types: ["version-update:semver-major"]
      - dependency-name: "Microsoft.Extensions.*"
        update-types: ["version-update:semver-major"]
      - dependency-name: "Microsoft.EntityFrameworkCore*"
        update-types: ["version-update:semver-major"]
```

Add `dotnet-ef` or base images such as `dotnet/*` (Docker) in the same way when the repository uses them and they follow the framework. Check the majors of packages on their own release train by hand.

## Check that Dependabot reads the file

1. Merge the file to the default branch. Dependabot reads it from there.
2. Open the repository on GitHub: **Insights** > **Dependency graph** > **Dependabot**.
3. Each ecosystem in the file should be listed with a last-checked time and no error. Select **Recent update jobs** to see the log for a run.
4. After editing the file, GitHub starts a check by itself. To start one at once, select **Check for updates** on the ecosystem.
5. A syntax or directory error shows in the same tab. A missing ecosystem there means the entry is wrong or the manifest was not found at `directory`.
6. A failed update also shows as a run in **Actions**, but its check only says "Dependabot encountered an error performing the update" and links to the job on the Dependabot tab, which needs write access. The job log expires, so copy the error text into the issue while it is there.

## Existing files

Checked 2026-12-28 (Oslo) by reading each file on the default branch. These files are not changed here; each repository adapts its own file in its own issue.

| Repository | Ecosystems and directory | Schedule | Limit | Grouping | Ignore rules |
| --- | --- | --- | --- | --- | --- |
| this repository | `github-actions` `/`, `npm` `/tools/workflow-validator` | weekly | 10, 5 | none | none |
| cvsmia | `github-actions` `/`, `nuget` `/src` (private GitHub Packages feed via `registries`) | weekly | 5, 5 | none | none |
| KaremoSuite | `nuget` `/` and `/src/Karemo/*`, `github-actions` `/` and `/.github/actions/setup-dotnet` | monthly | 5, 5 | minor and patch per ecosystem | `xunit.v3` and `xunit.runner.visualstudio` majors (issue #387); `Microsoft.EntityFrameworkCore*` majors (issue #463) |
| ScreenshotKit | `github-actions` `/`, `nuget` `/` | monthly | default | one group per ecosystem, all updates (majors included) | none |
| ravnly | `npm` `/src/Ravnly.Web`, `nuget` `/`, `github-actions` `/`, `docker` `/` | monthly | 5 on `npm` and `nuget`, default on the others | minor and patch on `npm` and `nuget`; all updates on `github-actions` and `docker` | `typescript` >= 6.1.0 (issue #28); .NET framework-bound packages and `dotnet-ef` majors; `dotnet/*` image majors; all with a reason |

Differences from the template:

- Weekly instead of monthly: this repository and cvsmia.
- No grouping: this repository and cvsmia.
- Majors inside the group: ScreenshotKit, and `github-actions` and `docker` in ravnly.
- Limit missing (default 5 per Dependabot): ScreenshotKit, and `github-actions` and `docker` in ravnly.
- Extra `labels` or `reviewers`: this repository (`area:ci-cd`), cvsmia (`reviewers`), KaremoSuite (`reviewers` on `github-actions`, label `dependencies`).
- ravnly's .NET and `dotnet/*` `ignore` comments give the reason (target framework, #235) but no issue that removes the rule; the template asks for one.
- KaremoSuite and ravnly are closest to the template. KaremoSuite shows `directories:` for project subfolders and a composite action.
- This repository's `npm` update jobs failed from 2026-09-25 until the package moved out of `.github/` (issue #84).
