set shell := ["bash", "-euo", "pipefail", "-c"]
set windows-shell := ["pwsh", "-NoLogo", "-NoProfile", "-NonInteractive", "-Command"]

# Use CODEQL_BIN to override the PATH-defined CLI. `github/codeql-action` places
# it in a different location.
codeql_dir := if env("CODEQL_BIN", "") == "" { "" } else { parent_directory(env("CODEQL_BIN")) }
path_sep := if os_family() == "windows" { ";" } else { ":" }
export PATH := if codeql_dir == "" { env("PATH") } else { codeql_dir + path_sep + env("PATH") }

import 'contrib/cache.just'
import 'contrib/codeql.just'
import 'contrib/sarif.just'

mod gha 'contrib/gha.just'

query_packs := "zeroize/src subtle/src"
test_dirs := replace(replace(`git ls-files -- '*/test/*/qlpack.yml'`, "/qlpack.yml", ""), "\n", " ")
ql_files := replace(`git ls-files -- '*.ql' '*.qll'`, "\n", " ")
ql_db := cache / "lint-db"
ql_sarif := cache / "lint.sarif"

default:
    @just --list

# Validate that queries compile
compile: init
    codeql query compile --check-only --threads=0 {{ query_packs }}

# Format tracked QL files in-place
fmt-apply:
    codeql query format --in-place {{ ql_files }}

# Validate that tracked QL files are formatted
fmt-check:
    codeql query format --check-only {{ ql_files }}

# Fetch the packs queries depend on
init: (_pack-install "common/src") (_pack-install "zeroize/src") \
    (_pack-install "subtle/src")

_pack-install dir:
    codeql pack install {{ dir }}

# Publish the packs to GitHub's container registry, library pack first
publish: init (_pack-publish "common/src") (_pack-publish "zeroize/src") \
    (_pack-publish "subtle/src")

_pack-publish dir:
    codeql pack publish --threads=0 {{ dir }}

# Run the query tests
test: init _test-install _test-fetch test-srclines
    codeql test run --threads=0 {{ test_dirs }}

# Check that the tests' `sourceLineContent` rows are as the generator writes them
[unix]
test-srclines:
    python3 contrib/check_srclines.py {{ test_dirs }}

[windows]
test-srclines:
    python contrib/check_srclines.py {{ test_dirs }}

# Each test is a pack of its own, resolving its dependencies through a lock
[unix]
_test-install:
    for d in {{ test_dirs }}; do codeql pack install "$d"; done

[windows]
_test-install:
    foreach ($d in '{{ test_dirs }}' -split ' ') { codeql pack install $d; \
        if ($LASTEXITCODE) { exit $LASTEXITCODE } }

# Ready `rust-src` and the tests' crates first, so tests extracting at once do not race
[unix]
_test-fetch: _cache
    python3 contrib/fetch_test_crates.py {{ cache }}/test-crates {{ test_dirs }}

[windows]
_test-fetch: _cache
    python contrib/fetch_test_crates.py {{ cache }}/test-crates {{ test_dirs }}

# Run CodeQL's own queries for QL over the packs, writing SARIF
lint: _ql-extractor _cache && (_sarif-report ql_sarif ".")
    codeql database create {{ ql_db }} --overwrite --language=ql \
        --search-path={{ ql_extractor }}{{ path_sep }}{{ ql_src }} --source-root=. \
        --codescanning-config={{ ql_config }}
    codeql database analyze {{ ql_db }} {{ ql_suite }} --threads=0 \
        --additional-packs={{ ql_src }} --format=sarif-latest --output={{ ql_sarif }}
