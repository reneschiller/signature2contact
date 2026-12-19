#!/usr/bin/env python3
"""Extract the CHANGELOG.md section for a release tag (e.g. v0.10.1) as release notes.

Usage: python3 tools/release-notes.py v0.10.1
Prints the CHANGELOG section body (without the "## [x.y.z]" header) or nothing
if the version has no CHANGELOG entry yet.
"""
import re
import sys


def main() -> int:
    if len(sys.argv) < 2:
        print("usage: release-notes.py vX.Y.Z", file=sys.stderr)
        return 2
    tag = sys.argv[1]
    version = tag.lstrip("v")
    with open("CHANGELOG.md", encoding="utf-8") as f:
        text = f.read()
    m = re.search(
        rf"^## \[{re.escape(version)}\][^\n]*\n(.*?)(?=^## \[|\Z)",
        text,
        re.S | re.M,
    )
    if m:
        print(m.group(1).strip())
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
