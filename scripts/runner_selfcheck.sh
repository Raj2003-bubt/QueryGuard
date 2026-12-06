#!/usr/bin/env bash
# =====================================================================
#  Tests the test runner itself: plants 4 deliberately WRONG expectations
#  (exit code, location, error count, message text) in a temporary copy of the
#  project and checks that tests/run_tests.sh reports exactly those 4 as FAIL.
#  The real project files are never changed.
#  Usage (WSL/Linux):  bash scripts/runner_selfcheck.sh [label]
#  Evidence:           docs/evidence/<label>_runner_selfcheck.log
# =====================================================================
set -u
cd "$(dirname "$0")/.."
LABEL="${1:-current}"
LOG="docs/evidence/${LABEL}_runner_selfcheck.log"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
cp -r src tests Makefile "$TMP"/
rm -f "$TMP/tests/last_run.log"
{
    echo "# $LABEL runner self-check — $(date '+%Y-%m-%d %H:%M:%S %Z')"
    make -s -C "$TMP" >/dev/null 2>&1 || { echo "build FAILED"; exit 1; }
    plant() {   # plant <file> <sed expression> <what is wrong>
        if grep -q "$(echo "$2" | sed -E 's#^s/(.*)/.*/$#\1#')" "$TMP/$1"; then
            sed -i "$2" "$TMP/$1"; echo "planted: $1 — $3"
        else
            echo "could not plant in $1 (header changed?)"; exit 1
        fi
    }
    plant tests/valid/m2_01_insert_all_columns.sql        's/^-- expect: 0$/-- expect: 3 SEMANTIC/' "wrong exit code"
    plant tests/invalid/m2_s01_insert_unknown_table.sql   's/^-- at: 6:13$/-- at: 6:14/'            "wrong column"
    plant tests/invalid/m2_s07_insert_text_number_swap.sql 's/^-- errors: 2$/-- errors: 3/'         "wrong error count"
    plant tests/invalid/m2_x01_insert_missing_into.sql    's/expecting INTO$/expecting FROM/'       "wrong message text"
    echo
    (cd "$TMP" && bash tests/run_tests.sh ./queryguard) > "$TMP/run.out" 2>&1
    grep -E '^  FAIL|^RESULT' "$TMP/run.out"
    nfail=$(grep -c '^  FAIL' "$TMP/run.out")
    expected="invalid/m2_s01_insert_unknown_table.sql invalid/m2_s07_insert_text_number_swap.sql invalid/m2_x01_insert_missing_into.sql valid/m2_01_insert_all_columns.sql"
    got=$(grep '^  FAIL' "$TMP/run.out" | awk '{print $2}' | sort | tr '\n' ' ' | sed 's/ $//')
    echo
    if [ "$nfail" = "4" ] && [ "$got" = "$expected" ]; then
        echo "runner self-check: PASS (exactly the 4 planted mistakes were reported)"
    else
        echo "runner self-check: FAIL (failures reported: $nfail; $got)"
    fi
} > "$LOG" 2>&1
cat "$LOG"
grep -q '^runner self-check: PASS' "$LOG"
