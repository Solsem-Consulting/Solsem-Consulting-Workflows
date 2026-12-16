#!/usr/bin/env python3
"""Validate the shared agent rules in local repository checkouts."""

import argparse
import json
from pathlib import Path
import re
import sys
from urllib.parse import unquote


MARKER = re.compile(r"^<!-- solsem-agent-rules:v[1-9]\d* -->$", re.MULTILINE)
SHARED_HEADING = "## Shared agent rules"
LEGACY_HEADINGS = re.compile(
    r"^#{2,6}\s+(?:Shared operating baseline|Branches and PRs|"
    r"Branches, PRs and subscription|Felles agentregler|"
    r"Shared agent rules \(Felles agentregler\))\s*$",
    re.IGNORECASE | re.MULTILINE,
)


def without_fences(markdown):
    return re.sub(r"^ {0,3}(`{3,}|~{3,})[^\n]*\n.*?^ {0,3}\1[ \t]*$",
                  "", markdown, flags=re.MULTILINE | re.DOTALL)


def shared_block(policy):
    section = re.search(
        r"^## Shared block in `AGENTS\.md`$.*?^```\n(.*?)\n```$",
        policy, re.MULTILINE | re.DOTALL,
    )
    if not section:
        raise ValueError("Missing fenced shared block in docs/agent-regler.md")
    block = section.group(1)
    if not block.startswith(SHARED_HEADING + "\n") or len(MARKER.findall(block)) != 1:
        raise ValueError("The canonical shared block needs its heading and one version marker")
    return block


def sibling_paths(markdown):
    inline_code = re.findall(r"`([^`\n]+)`", markdown)
    link_targets = re.findall(r"\]\(<?(\.\./[^\s)>]+)>?", markdown)
    paths = set()
    for value in inline_code + link_targets:
        value = unquote(value.split("#", 1)[0]).replace("\\", "/")
        if re.fullmatch(r"\.\./[\w. -]+(?:/[\w. -]+)*/?", value):
            parts = value[3:].rstrip("/").split("/")
            if all(part not in (".", "..") for part in parts):
                paths.add("/".join(parts))
    return sorted(paths)


def check_repository(root, canonical, siblings_dir):
    errors = []

    def read(relative_path):
        try:
            return (root / relative_path).read_text(encoding="utf-8-sig")
        except (OSError, UnicodeError) as exc:
            errors.append(f"Cannot read {relative_path}: {exc}")
            return None

    agents = without_fences(read("AGENTS.md") or "")
    canonical_matches = re.findall(r"^" + re.escape(canonical) + r"$", agents, re.MULTILINE)
    if (len(canonical_matches) != 1
            or agents.splitlines().count(SHARED_HEADING) != 1
            or len(MARKER.findall(agents)) != 1):
        errors.append("AGENTS.md must contain the canonical shared block and its version marker once")
    for heading in LEGACY_HEADINGS.findall(agents):
        errors.append(f"Legacy heading in AGENTS.md: {heading.strip()}")

    claude = without_fences(read("CLAUDE.md") or "")
    claude = re.sub(r"<!--.*?-->", "", claude, flags=re.DOTALL)
    if not re.search(r"^@(?:\./)?AGENTS\.md[ \t]*$", claude, re.MULTILINE):
        errors.append("CLAUDE.md must import the root AGENTS.md with @AGENTS.md")

    style_path = ".claude/output-styles/caveman.md"
    style = read(style_path)
    if style is not None:
        match = re.match(r"^---\n(.*?)\n---(?:\n|$)", style, re.DOTALL)
        if not match or not re.search(r"^name:\s*Caveman\s*$", match.group(1), re.MULTILINE):
            errors.append(f"{style_path} must define the Caveman output style")

    settings_path = ".claude/settings.json"
    raw_settings = read(settings_path)
    if raw_settings is not None:
        try:
            settings = json.loads(raw_settings)
        except json.JSONDecodeError as exc:
            errors.append(f"Invalid JSON in {settings_path}: {exc}")
        else:
            if not isinstance(settings, dict) or settings.get("outputStyle") != "Caveman":
                errors.append(f"{settings_path} must select the Caveman output style")

    # A local copy of the policy is an optional offline fallback.
    for relative in sibling_paths(agents.replace(canonical, "", 1)):
        sibling = relative.split("/", 1)[0]
        if not (siblings_dir / sibling).is_dir():
            errors.append(f"Missing sibling checkout for ../{relative}: {siblings_dir / sibling}")
        elif not (siblings_dir / relative).exists():
            errors.append(f"Missing path in sibling checkout: ../{relative}")

    return errors


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("repositories", type=Path, nargs="+", help="repository checkout roots")
    parser.add_argument(
        "--siblings-dir", type=Path,
        help="directory containing sibling checkouts (default: each repository's parent)",
    )
    args = parser.parse_args()
    policy_path = Path(__file__).resolve().parents[1] / "docs/agent-regler.md"
    try:
        canonical = shared_block(policy_path.read_text(encoding="utf-8-sig"))
    except (OSError, UnicodeError, ValueError) as exc:
        print(f"{policy_path}: {exc}", file=sys.stderr)
        return 1

    failed = False
    for root in args.repositories:
        root = root.resolve()
        siblings_dir = args.siblings_dir.resolve() if args.siblings_dir else root.parent
        errors = check_repository(root, canonical, siblings_dir)
        if errors:
            failed = True
            for error in errors:
                print(f"{root.name}: {error}", file=sys.stderr)
        else:
            print(f"{root.name}: agent rules OK")
    return int(failed)


if __name__ == "__main__":
    sys.exit(main())
