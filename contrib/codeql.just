# Sets up GitHub QL-for-QL package

# QL-for-QL is not published as a pack, so its extractor and queries come from
# the github/codeql submodule, pinned at the tag matching .codeqlversion.
ql_src := "third_party/codeql"
ql_extractor := ql_src / "ql/extractor-pack"
# Its code scanning suite, less the rules contrib/ql_lint.qls opts out of
ql_suite := "contrib/ql_lint.qls"
# What the QL database indexes: this repository, less github/codeql
ql_config := "contrib/ql_lint.yml"
# Where the CLI looks for an extractor's binary, as `CODEQL_PLATFORM` names it
ql_platform := if os() == "windows" {
    "win64"
} else if os() == "macos" {
    "osx64"
} else if arch() == "aarch64" {
    "linux-arm64"
} else {
    "linux64"
}
bin_suffix := if os() == "windows" { ".exe" } else { "" }
ql_tool := ql_platform / "extractor" + bin_suffix
ql_build := if os_family() == "windows" {
    "$ErrorActionPreference = 'Stop'; " +
    "$PSNativeCommandUseErrorActionPreference = $true; " +
    "Set-Location " + ql_src + "/ql; ./scripts/create-extractor-pack.ps1"
} else if ql_platform == "linux-arm64" {
    "cd " + ql_src + "/ql && bash scripts/create-extractor-pack.sh && " +
    "cp -R extractor-pack/tools/linux64 extractor-pack/tools/linux-arm64"
} else {
    "cd " + ql_src + "/ql && bash scripts/create-extractor-pack.sh"
}

# Build the QL extractor from the submodule, once
_ql-extractor: _ql-submodule
    {{ if path_exists(ql_extractor / "tools" / ql_tool) == "true" { "" } else { ql_build } }}

_ql-submodule:
    git submodule update --init --depth 1 {{ ql_src }}
