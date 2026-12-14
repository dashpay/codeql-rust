# Prints SARIF results as path:line: rule: message, failing if there are any

# jq program printing each result, given $prefix
sarif_jq_result := (
    '.runs[].results[] | .locations[0].physicalLocation as $at | ' +
    '"\($prefix)/\($at.artifactLocation.uri):\($at.region.startLine): ' +
    '\(.ruleId): \(.message.text | gsub("\r?\n"; " "))"'
)

# `prefix` is the directory the result paths are relative to
[unix]
_sarif-report sarif prefix:
    @command -v jq >/dev/null || \
        { echo "jq not found; install it to read {{ sarif }}" >&2; exit 1; }
    @jq -r --arg prefix '{{ prefix }}' '{{ sarif_jq_result }}' '{{ sarif }}'
    @jq -e '[.runs[].results[]] | length == 0' '{{ sarif }}' >/dev/null

[windows]
[script("pwsh", "-NoLogo", "-NoProfile", "-NonInteractive", "-File")]
_sarif-report sarif prefix:
    $results = @((Get-Content -Raw '{{ sarif }}' | ConvertFrom-Json).runs.results |
        Where-Object { $_ })
    foreach ($r in $results) {
        $at = $r.locations[0].physicalLocation
        $text = $r.message.text -replace '\r?\n', ' '
        "{{ prefix }}/$($at.artifactLocation.uri):$($at.region.startLine): $($r.ruleId): $text"
    }
    exit [int]($results.Count -gt 0)
