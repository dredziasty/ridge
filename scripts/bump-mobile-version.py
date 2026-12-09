#!/usr/bin/env python3
"""
Bump `version: X.Y.Z+N` inside `apps/mobile/pubspec.yaml`.

Always increments `versionCode` (+N -> +(N+1)) to satisfy Android's strict
monotonic upgrade requirement and Ridge's in-app self-updater comparison.
"""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_PUBSPEC = ROOT / "apps" / "mobile" / "pubspec.yaml"

VERSION_LINE_RE = re.compile(
    r"^(?P<prefix>\s*version\s*:\s*)"
    r"(?P<major>[0-9]+)\.(?P<minor>[0-9]+)\.(?P<patch>[0-9]+)"
    r"(?P<pre>-[0-9A-Za-z.-]+)?"
    r"\+(?P<code>[0-9]+)"
    r"(?P<suffix>\s*(?:#.*)?)$"
)

BUMP_LEVELS = ("patch", "minor", "major", "build")


def compute_next_version(version_line: str, level: str) -> tuple[str, str, str]:
    """Return `(updated_line, old_version, new_version)` for a pubspec version line."""
    if level not in BUMP_LEVELS:
        raise ValueError(f"Unsupported bump level '{level}' (expected one of {BUMP_LEVELS})")

    match = VERSION_LINE_RE.match(version_line)
    if not match:
        raise ValueError(f"Invalid pubspec version line: {version_line!r}")

    major = int(match.group("major"))
    minor = int(match.group("minor"))
    patch = int(match.group("patch"))
    pre = match.group("pre") or ""
    code = int(match.group("code"))
    if code <= 0:
        raise ValueError("versionCode in pubspec.yaml must be > 0")

    old_ver = f"{major}.{minor}.{patch}{pre}+{code}"
    next_code = code + 1

    if level == "major":
        next_ver = f"{major + 1}.0.0+{next_code}"
    elif level == "minor":
        next_ver = f"{major}.{minor + 1}.0+{next_code}"
    elif level == "patch":
        next_ver = f"{major}.{minor}.{patch + 1}+{next_code}"
    else:  # build
        next_ver = f"{major}.{minor}.{patch}{pre}+{next_code}"

    updated_line = f"{match.group('prefix')}{next_ver}{match.group('suffix')}"
    return updated_line, old_ver, next_ver


def bump_pubspec(pubspec_path: Path, level: str, *, dry_run: bool = False) -> tuple[str, str]:
    raw = pubspec_path.read_text(encoding="utf-8")
    newline = "\r\n" if "\r\n" in raw else "\n"
    trailing_newline = raw.endswith(("\n", "\r\n"))
    lines = raw.splitlines()

    old_ver: str | None = None
    new_ver: str | None = None
    updated_lines: list[str] = []

    for line in lines:
        if old_ver is None and VERSION_LINE_RE.match(line):
            new_line, old_ver, new_ver = compute_next_version(line, level)
            updated_lines.append(new_line)
        else:
            updated_lines.append(line)

    if old_ver is None or new_ver is None:
        raise ValueError(f"Could not find `version: X.Y.Z+N` in {pubspec_path}")

    if not dry_run:
        output = newline.join(updated_lines) + (newline if trailing_newline else "")
        pubspec_path.write_text(output, encoding="utf-8")

    return old_ver, new_ver


def main() -> int:
    parser = argparse.ArgumentParser(description="Bump Ridge Mobile pubspec.yaml version")
    parser.add_argument(
        "level",
        nargs="?",
        choices=BUMP_LEVELS,
        default="patch",
        help="Bump level: patch (default), minor, major, or build (versionCode only)",
    )
    parser.add_argument(
        "--pubspec",
        type=Path,
        default=DEFAULT_PUBSPEC,
        help="Path to pubspec.yaml (default: apps/mobile/pubspec.yaml)",
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Print the next version without modifying pubspec.yaml",
    )
    args = parser.parse_args()

    old_ver, new_ver = bump_pubspec(args.pubspec, args.level, dry_run=args.dry_run)
    prefix = "[dry-run] " if args.dry_run else ""
    print(f"{prefix}ridge_mobile version ({args.level}): {old_ver} -> {new_ver}")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        raise SystemExit(1)
