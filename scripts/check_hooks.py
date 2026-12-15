#!/usr/bin/env python3
"""check that every hook of the original package is registered in the sources

tests/hooks.tsv is the table extracted from the shipped binary: index, class,
selector, and the address of the original callback. The sources register their
hooks as {"Class", "selector", ...} entries, so the table and the sources can be
compared directly.
"""

import collections
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
TABLE = ROOT / "tests" / "hooks.tsv"
SOURCES = sorted((ROOT / "app").glob("*.m"))

ENTRY = re.compile(r'\{\s*"([A-Za-z0-9_]+)"\s*,\s*"([^"]+)"')


def expected():
    rows = []
    for line in TABLE.read_text().splitlines():
        parts = line.split("\t")
        if len(parts) < 3:
            continue
        rows.append((parts[1], parts[2]))
    return rows


def registered():
    found = []
    for path in SOURCES:
        for match in ENTRY.finditer(path.read_text()):
            found.append((match.group(1), match.group(2)))
    return found


def main():
    want = expected()
    have = registered()
    # the original registers a few selectors twice with different callbacks
    # (CALayer setBorderColor:), so compare the multisets, not the sets
    want_count = collections.Counter(want)
    have_count = collections.Counter(have)

    missing = []
    extra = []
    for row, needed in want_count.items():
        shortfall = needed - have_count[row]
        missing.extend([row] * max(0, shortfall))
    for row, given in have_count.items():
        surplus = given - want_count[row]
        extra.extend([row] * max(0, surplus))
    duplicated = []

    if missing:
        print("missing hooks:")
        for cls, sel in missing:
            print("  %s %s" % (cls, sel))
    if extra:
        print("hooks that are not in the original table:")
        for cls, sel in extra:
            print("  %s %s" % (cls, sel))

    registered_ok = len(want) - len(missing)
    print("%d of %d hooks registered" % (registered_ok, len(want)))
    if missing or extra:
        return 1
    if len(have) != len(want):
        print("registration count %d does not match the table %d" % (len(have), len(want)))
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
