#!/bin/bash
# Runs statusline.sh with a fake curl and checks how it handles usage API responses.
set -u

root="$(cd "$(dirname "$0")/.." && pwd)"
script="${root}/statusline.sh"
fixtures="${root}/test/fixtures"
input='{"model":{"display_name":"Test"},"cwd":"/"}'

failed=0

run_case() {
    local fixture="$1"
    work=$(mktemp -d)
    mkdir -p "${work}/bin" "${work}/cache"
    cat > "${work}/bin/curl" <<EOF
#!/bin/bash
cat "${fixtures}/${fixture}"
EOF
    chmod +x "${work}/bin/curl"
    output=$(echo "$input" | env \
        PATH="${work}/bin:${PATH}" \
        HOME="${work}" \
        CLAUDE_CODE_OAUTH_TOKEN="test-token" \
        CLAUDE_STATUSLINE_CACHE_DIR="${work}/cache" \
        bash "$script" | sed 's/\x1b\[[0-9;]*m//g')
    cache="${work}/cache/statusline-usage-cache.json"
}

check() {
    local name="$1" cond="$2"
    if eval "$cond"; then
        echo "ok   - ${name}"
    else
        echo "FAIL - ${name}"
        echo "$output" | sed 's/^/       | /'
        failed=1
    fi
}

run_case "no_five_hour.json"
check "no five_hour: response is cached" '[ -f "$cache" ]'
check "no five_hour: weekly shows fresh value" 'echo "$output" | grep -q "weekly .* 73%"'
check "no five_hour: current line shows off" 'echo "$output" | grep -q "^current off$"'
rm -rf "$work"

run_case "with_five_hour.json"
check "with five_hour: response is cached" '[ -f "$cache" ]'
check "with five_hour: current line is shown" 'echo "$output" | grep -q "^current .* 12%"'
check "with five_hour: weekly is shown" 'echo "$output" | grep -q "weekly .* 40%"'
rm -rf "$work"

run_case "error.json"
check "error: response is not cached" '[ ! -f "$cache" ]'
check "error: no rate lines" '! echo "$output" | grep -q "weekly"'
rm -rf "$work"

exit $failed
