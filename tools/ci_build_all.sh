#!/usr/bin/env bash
# Builds BreatheFree for every watch in manifest.xml and writes
# ci-results/build/: the compiler output and SUMMARY.md (failures and the
# distinct warnings). One store export (.iq) builds all watches in a single
# compiler run; only if that fails are the watches built one by one (4 at a
# time) to list every failure. Exits non-zero if any watch fails.
#
# Usage: tools/ci_build_all.sh <developer_key.der>
set -u
KEY="$1"
OUT=ci-results/build
rm -rf "$OUT"
mkdir -p "$OUT/logs" bin

total=$(grep -c 'product id=' manifest.xml)
failed=0
if monkeyc -e -f monkey.jungle -o bin/BreatheFree.iq -y "$KEY" -w >"$OUT/export.txt" 2>&1; then
    mode="single export"
else
    mode="per-watch builds after a failed export"
    build_one() {
        local d="$1"
        mkdir -p "bin/$d"
        if monkeyc -d "$d" -f monkey.jungle -o "bin/$d/BreatheFree.prg" -y "$KEY" -w >"$OUT/logs/$d.txt" 2>&1; then
            echo ok >"$OUT/logs/$d.status"
        else
            echo FAILED >"$OUT/logs/$d.status"
        fi
    }
    export -f build_one
    export KEY OUT
    grep -o 'product id="[^"]*"' manifest.xml | cut -d'"' -f2 | xargs -P 4 -I{} bash -c 'build_one {}'
    failed=$(grep -l FAILED "$OUT"/logs/*.status 2>/dev/null | wc -l)
fi

{
    echo "# Build results"
    echo
    echo "Commit: ${GITHUB_SHA:-local}  "
    echo "Watches: $total, failed: $failed ($mode)"
    echo
    if [ "$failed" -gt 0 ]; then
        echo "## Failed"
        for s in $(grep -l FAILED "$OUT"/logs/*.status); do
            d=$(basename "$s" .status)
            echo "### $d"
            echo '```'
            grep -E "ERROR|Error|error" "$OUT/logs/$d.txt" | head -20
            echo '```'
        done
        echo
    fi
    # Firmware versions of supported watches that are older than
    # minApiLevel are left out of the store package. That is expected and
    # can't be fixed in the code, so those notes are listed separately.
    IGNORED="is being ignored by the package tool because it does not support the minimum API Level"
    echo "## Distinct warnings (all watches)"
    echo
    echo '```'
    cat "$OUT/export.txt" "$OUT"/logs/*.txt 2>/dev/null | grep -E "^WARNING" | grep -v "$IGNORED" \
        | sed -E 's/^WARNING: [^:]+: /WARNING: /' | sort | uniq -c | sort -rn | head -100
    echo '```'
    echo
    echo "## Expected: older firmware left out of the store package (below minApiLevel)"
    echo
    echo '```'
    cat "$OUT/export.txt" 2>/dev/null | grep "$IGNORED" | sed -E "s/^WARNING: //; s/ is being ignored.*//"
    echo '```'
} >"$OUT/SUMMARY.md"

cat "$OUT/SUMMARY.md"
[ "$failed" -eq 0 ]
