#!/usr/bin/env python3
#
# Copyright (c) 2026-present, The Dash Core developers
# SPDX-License-Identifier: MIT
# See the accompanying file LICENSE or https://opensource.org/license/MIT
#

"""Installs `rust-src` and fetches the crates the tests depend on.

Tests that extract at once share them. Where `rust-src` is missing, the first
test extracts before it is in place, without the standard library, so its
results change. Installing and fetching everything first leaves no race.
"""

from __future__ import annotations

import re
import shutil
import subprocess
import sys
import tomllib
from pathlib import Path

sys.dont_write_bytecode = True

ENTRY = re.compile(r"^\s*-\s*(.+?)\s*$")


def dependencies(options: Path) -> list[str]:
    """Returns the `qltest_dependencies` entries of an `options.yml`."""
    found, inside = [], False
    for line in options.read_text().splitlines():
        if not line.startswith((" ", "-")):
            inside = line.startswith("qltest_dependencies:")
        elif inside and (m := ENTRY.match(line)):
            found.append(m[1])
    return found


def merged(entries: list[str]) -> dict[str, dict]:
    """Merges entries by crate, keeping the first version and every feature."""
    crates: dict[str, dict] = {}
    for entry in entries:
        for name, spec in tomllib.loads(entry).items():
            spec = {"version": spec} if isinstance(spec, str) else spec
            have = crates.setdefault(name, {"version": spec["version"], "features": set()})
            have["features"].update(spec.get("features", []))
    return crates


def manifest(crates: dict[str, dict]) -> str:
    lines = ["[workspace]", "[package]", 'name = "fetch"', 'version = "0.0.0"',
             'edition = "2021"', "[lib]", 'path = "lib.rs"', "[dependencies]"]
    for name, spec in sorted(crates.items()):
        features = ", ".join(f'"{f}"' for f in sorted(spec["features"]))
        lines.append(f'{name} = {{ version = "{spec["version"]}", features = [{features}] }}')
    return "\n".join(lines) + "\n"


def main(out: str, test_dirs: list[str]) -> int:
    entries = []
    for d in test_dirs:
        options = Path(d) / "options.yml"
        if options.is_file():
            entries += dependencies(options)
    root = Path(out)
    root.mkdir(parents=True, exist_ok=True)
    (root / "Cargo.toml").write_text(manifest(merged(entries)))
    (root / "lib.rs").write_text("")
    sysroot = subprocess.check_output(["rustc", "--print", "sysroot"], text=True).strip()
    library = Path(sysroot) / "lib" / "rustlib" / "src" / "rust" / "library" / "Cargo.toml"
    if not library.is_file() and shutil.which("rustup"):
        subprocess.run(["rustup", "component", "add", "rust-src"], check=True)
    manifest_path = str(root / "Cargo.toml")
    subprocess.run(["cargo", "fetch", "--quiet", "--manifest-path", manifest_path], check=True)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1], sys.argv[2:]))
