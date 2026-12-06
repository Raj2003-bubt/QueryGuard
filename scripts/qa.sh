#!/usr/bin/env bash
# =====================================================================
#  QueryGuard quality-assurance runs that go beyond `make test` / `make asan`.
#  Usage (WSL/Linux, from anywhere):   bash scripts/qa.sh m3 [all|sanitizers|robustness|coverage]
#  Evidence: docs/evidence/<label>_sanitizers.log, _robustness.log, _coverage.log
#  (only the stages that are run rewrite their log; `all` is the default and takes ~15 minutes)
#
#  1. Sanitizers one at a time, each in its own build, each on the full test suite:
#       AddressSanitizer (+LeakSanitizer), UndefinedBehaviorSanitizer, LeakSanitizer alone.
#     A tiny, deliberately broken "canary" program is compiled with the same flags first,
#     to prove that the sanitizer really reports errors in this environment.
#  2. Robustness: every test file cut off at every byte, plus pseudo-random token soups
#     and random bytes (fixed seeds, reproducible), run under ASan + UBSan.
#     Every run must end with an exit code 0-4, no sanitizer report, no hang (5 s limit).
#  3. Line/branch coverage of the source files, measured by gcov (gcc --coverage)
#     while the full test suite runs. Each file's figures are taken from its own
#     "File '...'" record; gcov's unlabeled grand total is reported separately. The line
#     figure of every file is cross-checked by recounting gcov's annotated .gcov output.
# =====================================================================
set -u
cd "$(dirname "$0")/.."
LABEL="${1:-qa}"
STAGE="${2:-all}"
case "$STAGE" in all|sanitizers|robustness|coverage) ;;
    *) echo "qa.sh: unknown stage '$STAGE' (all|sanitizers|robustness|coverage)" >&2; exit 4 ;; esac
want() { [ "$STAGE" = all ] || [ "$STAGE" = "$1" ]; }
san_status=0; rob_status=0; cov_status=0
EV=docs/evidence
TMP=$(mktemp -d)
mkdir -p "$EV"
trap 'rm -rf "$TMP" build-qa-asan build-qa-ubsan build-qa-lsan build-qa-full build-qa-cov' EXIT
status=0
SAN_REPORT='ERROR: (Address|Leak)Sanitizer|runtime error|SUMMARY: (Address|Leak|UndefinedBehavior)Sanitizer'

# build_variant <dir> <binary> <sanitizer CFLAGS> <LDFLAGS>
build_variant() {
    make -s BUILD_DIR="$1" TARGET="$2" \
         CFLAGS="-std=c11 -O1 -g -Wall -Wextra -fno-omit-frame-pointer $3" LDFLAGS="$4" >"$TMP/build.out" 2>&1
}

# ---------------------------------------------------------------- 1. sanitizers
SAN="$EV/${LABEL}_sanitizers.log"
if want sanitizers; then
{
    echo "# $LABEL sanitizer runs — $(date '+%Y-%m-%d %H:%M:%S %Z')"
    echo "# host: $(uname -srm); $(gcc --version | head -n 1)"
    echo

    cat > "$TMP/c_asan.c" <<'EOF'
#include <stdlib.h>
int main(void) { char *p = malloc(4); p[4] = 1; free(p); return 0; }   /* heap overflow */
EOF
    cat > "$TMP/c_ubsan.c" <<'EOF'
int main(int argc, char **argv) { int x = 2147483647; (void)argv; x += argc; return x != 0; } /* overflow */
EOF
    cat > "$TMP/c_lsan.c" <<'EOF'
#include <stdlib.h>
void *keep;
int main(void) { keep = malloc(16); keep = 0; return 0; }   /* leak */
EOF
    canary() {   # canary <name> <src> <flags> <env> <expected text>
        gcc -g -O0 $3 -o "$TMP/$1" "$TMP/$2" 2>&1
        out=$(env $4 "$TMP/$1" 2>&1); code=$?
        if [ "$code" = "99" ] && echo "$out" | grep -q "$5"; then
            echo "canary $1: detected ('$5', exit $code) -> sanitizer is active"
        else
            echo "canary $1: NOT detected (exit $code) -> FAIL"; return 1
        fi
    }
    canary asan  c_asan.c  "-fsanitize=address"   "ASAN_OPTIONS=exitcode=99"                      "heap-buffer-overflow" || status=1
    canary ubsan c_ubsan.c "-fsanitize=undefined -fno-sanitize-recover=all" "UBSAN_OPTIONS=exitcode=99" "signed integer overflow" || status=1
    canary lsan  c_lsan.c  "-fsanitize=leak"      "LSAN_OPTIONS=exitcode=99"                      "detected memory leaks" || status=1
    echo

    run_suite() {   # run_suite <title> <dir> <binary> <cflags> <ldflags> <env...>
        local title="$1" dir="$2" bin="$3" cf="$4" lf="$5"; shift 5
        echo "== $title"
        echo "   build flags: $cf"
        if ! build_variant "$dir" "$bin" "$cf" "$lf"; then
            cat "$TMP/build.out"; echo "   build FAILED"; return 1
        fi
        echo "   linked runtime: $(ldd "$bin" | grep -oE 'lib(asan|ubsan|lsan)[^ ]*' | tr '\n' ' ')"
        env "$@" bash tests/run_tests.sh "$bin" > "$TMP/suite.out" 2>&1; local rc=$?
        grep -E '^  FAIL' -A6 "$TMP/suite.out"
        grep '^RESULT' "$TMP/suite.out" | sed 's/^/   /'
        local reports
        reports=$(grep -cE "$SAN_REPORT" tests/last_run.log)
        echo "   sanitizer reports in full output: $reports"
        [ "$rc" = "0" ] && [ "$reports" = "0" ]
    }
    run_suite "AddressSanitizer (+ LeakSanitizer at exit)" build-qa-asan "$TMP/qg-asan" \
        "-fsanitize=address" "-fsanitize=address" \
        ASAN_OPTIONS=detect_leaks=1:exitcode=99 LSAN_OPTIONS=exitcode=99 || status=1
    run_suite "UndefinedBehaviorSanitizer (stop on first finding)" build-qa-ubsan "$TMP/qg-ubsan" \
        "-fsanitize=undefined -fno-sanitize-recover=all" "-fsanitize=undefined" \
        UBSAN_OPTIONS=print_stacktrace=1:halt_on_error=1:exitcode=99 || status=1
    run_suite "LeakSanitizer (standalone)" build-qa-lsan "$TMP/qg-lsan" \
        "-fsanitize=leak" "-fsanitize=leak" LSAN_OPTIONS=exitcode=99 || status=1
    echo
    echo "sanitizers overall: $([ $status -eq 0 ] && echo PASS || echo FAIL)"
} > "$SAN" 2>&1
san_status=$status
fi

# ---------------------------------------------------------------- 2. robustness
ROB="$EV/${LABEL}_robustness.log"
if want robustness; then
{
    echo "# $LABEL robustness runs (ASan + UBSan + LSan) — $(date '+%Y-%m-%d %H:%M:%S %Z')"
    BIN="$TMP/qg-full"
    build_variant build-qa-full "$BIN" "-fsanitize=address,undefined -fno-sanitize-recover=all" \
                  "-fsanitize=address,undefined" || { cat "$TMP/build.out"; echo "build FAILED"; }
    export ASAN_OPTIONS=detect_leaks=1:exitcode=99 LSAN_OPTIONS=exitcode=99 UBSAN_OPTIONS=halt_on_error=1:exitcode=99
    runs=0 bad=0
    declare -A codes=()
    check_input() {   # check_input <file> <description>
        local out code
        out=$(timeout 5 "$BIN" "$1" 2>&1); code=$?
        runs=$((runs + 1)); codes[$code]=$(( ${codes[$code]:-0} + 1 ))
        if [ "$code" -gt 4 ] || echo "$out" | grep -qE "$SAN_REPORT"; then
            bad=$((bad + 1))
            echo "FAIL ($2): exit $code"; echo "$out" | head -n 15 | sed 's/^/    | /'
            cp "$1" "$TMP/fail_$bad.sql"
        fi
    }

    echo "== A. every test file cut off after every byte (0 .. size)"
    files=0 bytes=0
    for f in tests/valid/*.sql tests/invalid/*.sql; do
        size=$(wc -c < "$f"); files=$((files + 1)); bytes=$((bytes + size))
        for k in $(seq 0 "$size"); do
            head -c "$k" "$f" > "$TMP/in.sql"
            check_input "$TMP/in.sql" "$f cut at $k"
        done
    done
    echo "   $files files, $bytes bytes -> prefixes checked"

    echo "== B. 1500 pseudo-random token soups (seed 2026)"
    LC_ALL=C awk 'BEGIN {
        srand(2026)
        n = split("SELECT FROM WHERE INSERT INTO VALUES UPDATE SET DELETE AND OR NOT " \
                  "students courses enrollments id name age cgpa dept title credits grade xyz " \
                  "* , ; ( ) = <> != < > <= >= 0 7 -3 3.5 -0.25 12abc 1. \047CSE\047 \047\047 " \
                  "\047it\047\047s\047 \047open \"dq\" @ # - + -- \n NULL JOIN ORDER BY", tok, " ")
        for (i = 1; i <= 1500; i++) {
            len = 1 + int(rand() * 40); s = ""
            for (j = 0; j < len; j++) s = s tok[1 + int(rand() * n)] " "
            print s > ("'"$TMP"'/soup_" i ".sql")
        }
    }'
    for i in $(seq 1 1500); do check_input "$TMP/soup_$i.sql" "soup $i"; done

    echo "== C. 300 inputs of random bytes 0-255 (seed 7), 1-400 bytes each"
    LC_ALL=C awk 'BEGIN {
        srand(7)
        for (i = 1; i <= 300; i++) {
            f = "'"$TMP"'/bytes_" i ".sql"; len = 1 + int(rand() * 400)
            for (j = 0; j < len; j++) printf "%c", int(rand() * 256) > f
            close(f)
        }
    }'
    for i in $(seq 1 300); do check_input "$TMP/bytes_$i.sql" "random bytes $i"; done

    echo
    echo "runs: $runs, failures: $bad"
    printf 'exit-code distribution:'; for c in "${!codes[@]}"; do printf ' %s=%s' "$c" "${codes[$c]}"; done; echo
    [ "$bad" = "0" ] || rob_status=1
    echo "robustness overall: $([ $rob_status -eq 0 ] && echo PASS || echo FAIL)"
} > "$ROB" 2>&1
grep -q '^robustness overall: PASS$' "$ROB" || rob_status=1
fi

# ---------------------------------------------------------------- 3. coverage
# The 7 source files written for this project (lexer.l / parser.y: their C actions and helpers).
COV_FILES="src/ast.c src/diag.c src/lexer.l src/main.c src/parser.y src/schema.c src/semantic.c"
COV="$EV/${LABEL}_coverage.log"
if want coverage; then
{
    echo "# $LABEL coverage (gcov, gcc --coverage, -O0) while running the full test suite — $(date '+%Y-%m-%d %H:%M:%S %Z')"
    echo "# $(gcov --version | head -n 1)"
    rm -rf build-qa-cov                      # fresh build => fresh .gcno/.gcda, no stale counts
    if build_variant build-qa-cov "$TMP/qg-cov" "-O0 --coverage" "--coverage"; then
        bash tests/run_tests.sh "$TMP/qg-cov" | grep '^RESULT' | sed 's/^/test suite: /'
        echo "fresh data files: $(ls build-qa-cov/*.gcda | wc -l) .gcda"
        # (a) gcov summary: one record per file = "File '...'" + Lines/Branches/Taken/Calls lines.
        #     A "Lines executed" line with no File header of its own is gcov's grand total.
        ( cd build-qa-cov && gcov -b -n -o . ./*.gcda 2>/dev/null ) > "$TMP/gcov_summary.txt"
        awk 'function emit() { if (f != "") print f "\t" l "\t" t; f = "" }
             /^File /              { emit(); f = $2; gsub(/\047/, "", f); l = "-"; t = "-"; next }
             /^Lines executed:/    { if (f != "" && l == "-") { l = $0 } else { emit(); total = $0 }; next }
             /^Taken at least once:/ { if (f != "") t = $0; next }
             END { emit(); if (total != "") print "TOTAL\t" total "\t-" }' "$TMP/gcov_summary.txt" > "$TMP/records.tsv"
        # (b) independent recount from the annotated sources (*.gcov): a line with a count is
        #     executed, "#####"/"=====" is executable but never run, "-" is not executable.
        #     gcov finds the sources (src/...) relative to its working directory, so it runs from
        #     the project root; its *.gcov files are then moved into the build directory.
        gcov -o build-qa-cov build-qa-cov/*.gcda >/dev/null 2>&1
        mv -- *.gcov build-qa-cov/ 2>/dev/null
        recount() {
            awk -F: '{ c = $1; gsub(/ /, "", c); sub(/\*$/, "", c) }
                     c ~ /^[0-9]+$/ { run++; n++ } c == "#####" || c == "=====" { n++ }
                     END { if (n > 0) printf "%.2f%% of %d", 100 * run / n, n; else print "none" }' "$1"
        }
        echo
        echo "Per source file — lines: gcov summary record | recount of the .gcov file | check;"
        echo "branches taken at least once (gcov summary record):"
        verified=0
        for src in $COV_FILES; do
            rec=$(awk -F'\t' -v s="$src" '$1 == s' "$TMP/records.tsv")
            nrec=$(printf '%s' "$rec" | grep -c .)
            lines=$(printf '%s' "$rec" | cut -f2 | sed 's/^Lines executed://')
            branches=$(printf '%s' "$rec" | cut -f3 | sed 's/^Taken at least once://')
            g="build-qa-cov/$(basename "$src").gcov"
            re=$([ -f "$g" ] && recount "$g" || echo "no .gcov file")
            if [ "$nrec" = 1 ] && [ -n "$lines" ] && [ "$lines" = "$re" ]; then
                chk=verified; verified=$((verified + 1))
            else
                chk="UNAVAILABLE (records: $nrec, summary '$lines' vs recount '$re')"; cov_status=1
            fi
            printf '  %-16s lines %-18s | recount %-18s | %-8s | branches %s\n' "$src" "$lines" "$re" "$chk" "$branches"
        done
        echo "verified files: $verified of $(echo $COV_FILES | wc -w)"
        echo
        echo "Generated code (informational, not written by hand):"
        awk -F'\t' '$1 ~ /(lex\.yy|parser\.tab)\.c$/ { sub(/^Lines executed:/, "", $2); sub(/^Taken at least once:/, "", $3);
                     printf "  %-28s lines %-18s branches %s\n", $1, $2, $3 }' "$TMP/records.tsv"
        echo "gcov grand total over every file above (incl. generated code): $(awk -F'\t' '$1 == "TOTAL" { sub(/^Lines executed:/, "", $2); print $2 }' "$TMP/records.tsv")"
        echo
        echo "Notes: lexer.l and parser.y figures cover the C code written in those files (rule actions"
        echo "and helper functions), mapped back by #line. Line coverage = lines run at least once by the"
        echo "test suite; it does not prove that every behaviour of those lines was checked."
    else
        cat "$TMP/build.out"; echo "coverage build FAILED"; cov_status=1
    fi
    echo "coverage overall: $([ $cov_status -eq 0 ] && echo PASS || echo FAIL)"
} > "$COV" 2>&1
grep -q '^coverage overall: PASS$' "$COV" || cov_status=1
fi

# ---------------------------------------------------------------- summary
if want sanitizers; then
    grep -E '^(canary|   RESULT|   sanitizer reports|== )' "$SAN"
    echo "sanitizers: $([ $san_status -eq 0 ] && echo PASS || echo FAIL)"
fi
if want robustness; then
    grep -E '^(   [0-9]+ files|runs:|exit-code)' "$ROB"
    echo "robustness: $([ $rob_status -eq 0 ] && echo PASS || echo FAIL)"
fi
if want coverage; then
    grep -E '^(test suite|fresh data|  src/|verified files|gcov grand)' "$COV"
    echo "coverage: $([ $cov_status -eq 0 ] && echo PASS || echo FAIL)"
fi
[ $san_status -eq 0 ] && [ $rob_status -eq 0 ] && [ $cov_status -eq 0 ] && echo "qa ($STAGE) overall: PASS" && exit 0
echo "qa ($STAGE) overall: FAIL"; exit 1
