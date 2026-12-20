#!/usr/bin/env python3
#
# Copyright (c) 2026-present, The Dash Core developers
# SPDX-License-Identifier: MIT
# See the accompanying file LICENSE or https://opensource.org/license/MIT
#

"""Writes a model pack of `sourceLineContent` rows for a Rust repository.

TODO(github/codeql#20771): the Rust extractor keeps no text of a `cfg` or a
`cfg_attr`. This compensates by pre-scanning sources and emitting each one as
a row, on one line and without comments, at the line it starts on. Remove once
the extractor supports token-tree extraction.
"""

from __future__ import annotations

import argparse
import datetime
import json
import re
import subprocess
import sys
from pathlib import Path

_ATTR_START = re.compile(r"#!?\[\s*(?:cfg|cfg_attr)\s*\(")
_CHAR_LITERAL = re.compile(r"'(?:\\.|\\u\{[0-9a-fA-F]+\}|[^\\'\n])'")
_RAW_STRING = re.compile(r'b?r(#*)"')
_TARGET_PACK = "dashpay/codeql-rust-common"
_TARGET_RANGE = "*"


def _blank(text: str) -> str:
  """Return *text* as spaces, keeping line breaks."""
  return "".join(c if c == "\n" else " " for c in text)


def strip_comments(text: str) -> tuple[str, str]:
  """
  Return *text* with each comment blanked out, keeping line breaks, and a copy
  with literals blanked out too.
  """
  out: list[str] = []
  bare: list[str] = []
  i, n = 0, len(text)
  while i < n:
    if text.startswith("//", i):
      end = text.find("\n", i)
      end = n if end < 0 else end
      out.append(" " * (end - i))
      bare.append(out[-1])
      i = end
    elif text.startswith("/*", i):
      # Block comments nest.
      depth, j = 1, i + 2
      while j < n and depth:
        if text.startswith("/*", j):
          depth, j = depth + 1, j + 2
        elif text.startswith("*/", j):
          depth, j = depth - 1, j + 2
        else:
          j += 1
      out.append(_blank(text[i:j]))
      bare.append(out[-1])
      i = j
    elif (raw := _RAW_STRING.match(text, i)) and (i == 0 or not text[i - 1].isalnum()):
      close = '"' + raw.group(1)
      end = text.find(close, raw.end())
      end = n if end < 0 else end + len(close)
      out.append(text[i:end])
      bare.append(_blank(out[-1]))
      i = end
    elif text[i] == '"':
      j = i + 1
      while j < n and text[j] != '"':
        j += 2 if text[j] == "\\" else 1
      out.append(text[i : j + 1])
      bare.append(_blank(out[-1]))
      i = j + 1
    elif text[i] == "'" and (char := _CHAR_LITERAL.match(text, i)):
      out.append(char.group(0))
      bare.append(_blank(out[-1]))
      i = char.end()
    else:
      out.append(text[i])
      bare.append(text[i])
      i += 1
  return "".join(out), "".join(bare)


def attribute_end(bare: str, start: int) -> int:
  """Return the index just past the `]` that closes the attribute at *start*."""
  depth, i, n = 0, start, len(bare)
  while i < n:
    c = bare[i]
    if c in "([{":
      depth += 1
    elif c in ")]}":
      depth -= 1
      if depth == 0:
        return i + 1
    i += 1
  return n


def one_line(attr: str) -> str:
  """Return *attr* on one line, without space inside its brackets."""
  attr = re.sub(r"\s+", " ", attr)
  return re.sub(r"\s+([)\]])", r"\1", re.sub(r"([(\[])\s+", r"\1", attr))


def cfg_attributes(text: str) -> list[tuple[int, str]]:
  """Return each `cfg` and `cfg_attr` attribute in *text*, by its first line."""
  code, bare = strip_comments(text)
  return [
    (bare.count("\n", 0, m.start()) + 1, one_line(code[m.start() : attribute_end(bare, m.start())]))
    for m in _ATTR_START.finditer(bare)
  ]


def repo_files(repo_root: Path, *pathspecs: str) -> list[Path]:
  """Return the tracked files *pathspecs* match, minus submodules."""
  listed = subprocess.run(  # noqa: S603
    ["git", "-C", str(repo_root), "ls-files", "-z", "--cached", "--", *pathspecs],  # noqa: S607
    check=True,
    capture_output=True,
    text=True,
  ).stdout
  # A submodule lists as its own directory, which is not a plain file.
  return [
    repo_root / name
    for name in sorted({name for name in listed.split("\0") if name})
    if (repo_root / name).is_file()
  ]


def source_lines(
  repo_root: Path,
  source_dirs: tuple[str, ...],
) -> list[tuple[str, int, str]]:
  """Return each `(file, line, content)` of a `cfg` or a `cfg_attr`."""
  rows: list[tuple[str, int, str]] = []
  for source_dir in source_dirs:
    pathspec = "*.rs" if source_dir in {"", "."} else f"{source_dir}/*.rs"
    for rs_file in repo_files(repo_root, pathspec):
      rel = str(rs_file.relative_to(repo_root))
      try:
        text = rs_file.read_text(encoding="latin-1")
      except OSError:
        continue
      rows.extend((rel, lineno, attr) for lineno, attr in cfg_attributes(text))
  return rows


def write_pack(out_dir: Path, pack_name: str, rows: list[tuple[str, int, str]]) -> None:
  """Write *rows* as a model pack named *pack_name* into *out_dir*."""
  out_dir.mkdir(parents=True, exist_ok=True)
  out_dir.joinpath("qlpack.yml").write_text(
    f"name: {pack_name}\n"
    "version: 0.0.0\n"
    "library: true\n"
    "extensionTargets:\n"
    f"  {_TARGET_PACK}: \"{_TARGET_RANGE}\"\n"
    "dataExtensions:\n"
    "  - \"*.model.yml\"\n",
    encoding="utf-8",
  )
  # JSON strings are valid YAML double-quoted scalars.
  data = "".join(
    f"      - [{json.dumps(f)}, {n}, {json.dumps(c)}]\n" for f, n, c in rows
  )
  timestamp = datetime.datetime.now(datetime.UTC).strftime("%Y-%m-%dT%H:%M:%SZ")
  out_dir.joinpath("source-lines.model.yml").write_text(
    f"# Generated by contrib/gen_srclines.py at {timestamp}\n"
    "extensions:\n"
    "  - addsTo:\n"
    f"      pack: {_TARGET_PACK}\n"
    "      extensible: sourceLineContent\n"
    f"    data:{' []' if not rows else ''}\n"
    f"{data}",
    encoding="utf-8",
  )


def main() -> int:
  parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
  parser.add_argument("out_dir", type=Path, help="directory to write the model pack into")
  parser.add_argument(
    "source_dirs",
    nargs="*",
    default=["."],
    help="directories to scan, relative to --root (default: all of it)",
  )
  parser.add_argument("--root", type=Path, default=Path.cwd(), help="repository root")
  parser.add_argument(
    "--pack-name",
    default="local/rust-source-lines",
    help="name of the model pack, as scope/name",
  )
  args = parser.parse_args()

  repo_root = args.root.resolve()
  rows = source_lines(repo_root, tuple(args.source_dirs))
  write_pack(args.out_dir, args.pack_name, rows)
  print(f"wrote {len(rows)} row(s) to {args.out_dir}", file=sys.stderr)
  return 0


if __name__ == "__main__":
  sys.exit(main())
