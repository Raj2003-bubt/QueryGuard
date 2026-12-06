#!/usr/bin/env bash
# Reproduces the M0 verification and saves evidence to docs/evidence/.
# Run from the project root inside WSL/Linux:   bash scripts/verify_m0.sh
set -u
cd "$(dirname "$0")/.."
EV=docs/evidence
mkdir -p "$EV"

{
    echo "# M0 build log — $(date '+%Y-%m-%d %H:%M:%S %Z')"
    echo "# host: $(uname -srm)"
    make versions
    echo
    echo "\$ make clean && make"
    make clean && make 2>&1
    echo "make exit status: $?"
    echo
    echo "# Bison conflict report (build/parser.output):"
    grep -iE 'conflict' build/parser.output || echo "no conflicts reported"
} > "$EV/m0_build.log" 2>&1
cat "$EV/m0_build.log"

{
    echo "# M0 test run — $(date '+%Y-%m-%d %H:%M:%S %Z')"
    echo "\$ make test"
    make test 2>&1
    echo "make test exit status: $?"
} > "$EV/m0_tests.log" 2>&1
echo; cat "$EV/m0_tests.log"

{
    echo "# M0 sanitizer run (AddressSanitizer + UBSan, leak detection on)"
    echo "\$ make asan"
    make asan 2>&1
    echo "make asan exit status: $?"
    echo
    echo "# Any sanitizer reports in the full asan test output:"
    grep -E 'ERROR: (Address|Leak)Sanitizer|runtime error' tests/last_run.log || echo "none"
} > "$EV/m0_asan.log" 2>&1
echo; tail -n 8 "$EV/m0_asan.log"
