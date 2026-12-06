#!/usr/bin/env bash
# Full verification of the current milestone; saves evidence to docs/evidence/.
# Run from anywhere inside WSL/Linux:   bash scripts/verify.sh m1
#   1. clean build with tool versions   -> <label>_build.log
#   2. compiler-warning and Bison-conflict counts
#   3. regression tests                 -> <label>_tests.log
#   4. tests under ASan + UBSan + LSan  -> <label>_asan.log
set -u
cd "$(dirname "$0")/.."
LABEL="${1:-current}"
EV=docs/evidence
mkdir -p "$EV"
status=0

{
    echo "# $LABEL build log — $(date '+%Y-%m-%d %H:%M:%S %Z')"
    echo "# host: $(uname -srm)"
    make versions
    echo
    echo "\$ make clean && make"
    make clean && make 2>&1
    echo "make exit status: $?"
} > "$EV/${LABEL}_build.log" 2>&1
build_ok=$(grep -c '^make exit status: 0$' "$EV/${LABEL}_build.log")
warnings=$(grep -ciE 'warning' "$EV/${LABEL}_build.log")
conflicts=$(grep -ciE 'conflict' build/parser.output 2>/dev/null)
{
    echo
    echo "# compiler/bison warnings in build output: $warnings"
    echo "# conflict lines in build/parser.output:  $conflicts"
} >> "$EV/${LABEL}_build.log"
[ "$build_ok" = "1" ] && [ "$warnings" = "0" ] && [ "$conflicts" = "0" ] || status=1

{
    echo "# $LABEL test run — $(date '+%Y-%m-%d %H:%M:%S %Z')"
    echo "\$ make test"
    make test 2>&1
    echo "make test exit status: $?"
} > "$EV/${LABEL}_tests.log" 2>&1
grep -q '^make test exit status: 0$' "$EV/${LABEL}_tests.log" || status=1

{
    echo "# $LABEL sanitizer run (AddressSanitizer + UBSan + LeakSanitizer; findings exit 99)"
    echo "\$ make asan"
    make asan 2>&1
    echo "make asan exit status: $?"
    echo
    echo "# sanitizer reports in the full asan test output:"
    grep -E 'ERROR: (Address|Leak)Sanitizer|runtime error' tests/last_run.log || echo "none"
} > "$EV/${LABEL}_asan.log" 2>&1
grep -q '^make asan exit status: 0$' "$EV/${LABEL}_asan.log" || status=1

echo "build ok: $build_ok | warnings: $warnings | conflicts: $conflicts"
grep '^RESULT' "$EV/${LABEL}_tests.log" | sed 's/^/tests: /'
grep '^RESULT' "$EV/${LABEL}_asan.log"  | sed 's/^/asan:  /'
tail -n 1 "$EV/${LABEL}_asan.log" | sed 's/^/sanitizer reports: /'
echo "overall: $([ $status -eq 0 ] && echo PASS || echo FAIL)"
exit $status
