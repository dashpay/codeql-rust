set shell := ["bash", "-euo", "pipefail", "-c"]
set windows-shell := ["pwsh", "-NoLogo", "-NoProfile", "-NonInteractive", "-Command"]

# Use CODEQL_BIN to override the PATH-defined CLI. `github/codeql-action` places
# it in a different location.
codeql_dir := if env("CODEQL_BIN", "") == "" { "" } else { parent_directory(env("CODEQL_BIN")) }
path_sep := if os_family() == "windows" { ";" } else { ":" }
export PATH := if codeql_dir == "" { env("PATH") } else { codeql_dir + path_sep + env("PATH") }

mod gha 'contrib/gha.just'

pack := "maint/codeql/rust"
ql_files := replace(`git ls-files -- '*.ql' '*.qll'`, "\n", " ")

default:
    @just --list

# Validate that queries compile
compile: init
    codeql query compile --check-only --threads=0 {{ pack }}

# Format tracked QL files in-place
fmt-apply:
    codeql query format --in-place {{ ql_files }}

# Validate that tracked QL files are formatted
fmt-check:
    codeql query format --check-only {{ ql_files }}

# Fetch the packs queries depend on
init:
    codeql pack install {{ pack }}
