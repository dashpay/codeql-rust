#!/usr/bin/env python3
#
# Copyright (c) 2026-present, The Dash Core developers
# SPDX-License-Identifier: MIT
# See the accompanying file LICENSE or https://opensource.org/license/MIT
#

"""Checks the `sourceLineContent` rows of each test against `gen_srclines.py`.

A row must be as the generator writes it, or as an older generator did: the
whole source line, trimmed. A test may leave a row out.
"""

from __future__ import annotations

import json
import re
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))

import gen_srclines  # noqa: E402

_ROW = re.compile(r"^\s*-\s*(\[.*\])\s*$")


def model_rows(model: Path) -> set[tuple[str, int, str]] | None:
  """Return the `sourceLineContent` rows of *model*, or None if it has none."""
  rows: set[tuple[str, int, str]] = set()
  found = inside = False
  for line in model.read_text(encoding="utf-8").splitlines():
    if line.strip().startswith("- addsTo:"):
      inside = False
    elif line.strip() == "extensible: sourceLineContent":
      found = inside = True
    elif inside and (row := _ROW.match(line)):
      f, n, c = json.loads(row.group(1))
      rows.add((f, n, c))
  return rows if found else None


def check(test_dir: Path) -> list[str]:
  """Return a message for each row of *test_dir* that is not as written."""
  errors: list[str] = []
  for model in sorted(test_dir.glob("*.model.yml")):
    rows = model_rows(model)
    if rows is None:
      continue
    written = set(gen_srclines.source_lines(test_dir, (".",)))

    def trimmed(f: str, n: int) -> str | None:
      lines = (test_dir / f).read_text(encoding="latin-1").splitlines()
      return lines[n - 1].strip() if 0 < n <= len(lines) else None

    for f, n, c in sorted(rows - written):
      if c != trimmed(f, n):
        errors.append(f"{model}: row {json.dumps([f, n, c])} is not as written")
  return errors


def main() -> int:
  errors = [e for d in sys.argv[1:] for e in check(Path(d).resolve())]
  for e in errors:
    print(e, file=sys.stderr)
  return 1 if errors else 0


if __name__ == "__main__":
  sys.exit(main())
