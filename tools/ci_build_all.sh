#!/usr/bin/env bash
# Builds BreatheFree for every watch in manifest.xml (4 at a time) and
# writes ci-results/build/: one log per watch and SUMMARY.md listing
# failures and the distinct compiler warnings. Exits non-zero if any
# watch fails to build.
#
# Usage: tools/ci_build_all.sh <developer_key.der>
set -u
KEY="$1"
OUT=ci-results/build
rm -rf "$OUT" bin
mkdir -p "$OUT/logs" bin

DEVICES=$(grep -o 'product id="[^"]*"' manifest.xml | cut -d'"' -f2)

build_one() {
    local d="$1"
    # Separate output folder per watch: parallel builds sharing one folder
    # clash over the compiler's intermediate files ("critical error").
    mkdir -p "bin/$d"
    if monkeyc -d "$d" -f monkey.jungle -o "bin/$d/BreatheFree.prg" -y "$KEY" -w >"$OUT/logs/$d.txt" 2>&1; then
        echo "$d ok" >"$OUT/logs/$d.status"
    else
        echo "$d FAILED" >"$OUT/logs/$d.status"
    fi
}
export -f build_one
export KEY OUT

echo "$DEVICES" | xargs -P 4 -I{} bash -c 'build_one {}'

# Retry failures one at a time, so a failure left is a real one.
for s in "$OUT"/logs/*.status; do
    if grep -q FAILED "$s"; then
        build_one "$(basename "$s" .status)"
    fi
done

total=$(echo "$DEVICES" | wc -w)
failed=$(cat "$OUT"/logs/*.status | grep -c FAILED || true)
{
    echo "# Build results"
    echo
    echo "Commit: ${GITHUB_SHA:-local}  "
    echo "Watches: $total, failed: $failed"
    echo
    if [ "$failed" -gt 0 ]; then
        echo "## Failed"
        echo
        for s in "$OUT"/logs/*.status; do
            if grep -q FAILED "$s"; then
                d=$(basename "$s" .status)
                echo "### $d"
                echo '```'
                grep -E "ERROR|Error|error" "$OUT/logs/$d.txt" | head -20
                echo '```'
            fi
        done
        echo
    fi
    echo "## Distinct warnings (all watches)"
    echo
    echo '```'
    cat "$OUT"/logs/*.txt | grep -E "^WARNING" | sed -E 's/^WARNING: [^:]+: /WARNING: /' | sort | uniq -c | sort -rn | head -100
    echo '```'
} >"$OUT/SUMMARY.md"

cat "$OUT/SUMMARY.md"
[ "$failed" -eq 0 ]
