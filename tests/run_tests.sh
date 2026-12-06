#!/usr/bin/env bash
# =====================================================================
#  QueryGuard regression tests.      Usage: bash tests/run_tests.sh [binary]
#
#  File tests: every tests/valid/*.sql and tests/invalid/*.sql starts with
#      -- expect: <exit-code> [CATEGORY]      e.g.  -- expect: 2 SYNTAX
#  and may also contain
#      -- errors: <n>                          exact number of error lines
#  A test passes only if the exit code matches, the first "error[...]" line
#  has the expected CATEGORY (or no error at all when exit code is 0),
#  and the error count matches when given.
#
#  CLI tests below check stdin, options and input errors.
#  Full output of every case is written to tests/last_run.log.
# =====================================================================
set -u

BIN="${1:-./queryguard}"
TEST_DIR="$(cd "$(dirname "$0")" && pwd)"
LOG="$TEST_DIR/last_run.log"
pass=0
fail=0

if [ ! -x "$BIN" ]; then
    echo "run_tests: binary '$BIN' not found or not executable (run 'make' first)" >&2
    exit 1
fi
: > "$LOG"

# record <name> <ok 0/1> <detail> <output>
record() {
    local name="$1" ok="$2" detail="$3" output="$4"
    {
        echo "===== $name ($detail)"
        echo "$output"
    } >> "$LOG"
    if [ "$ok" -eq 1 ]; then
        pass=$((pass + 1))
        printf '  PASS  %-45s %s\n' "$name" "$detail"
    else
        fail=$((fail + 1))
        printf '  FAIL  %-45s %s\n' "$name" "$detail"
        echo "$output" | sed 's/^/        | /'
    fi
}

# check_result <name> <exp_code> <exp_cat|""> <exp_errors|""> <got_code> <output>
check_result() {
    local name="$1" exp_code="$2" exp_cat="$3" exp_errors="$4" code="$5" out="$6"
    local ok=1 first_cat nerr detail

    first_cat=$(echo "$out" | grep -m1 -o '^error\[[A-Z]*\]' | sed -E 's/^error\[([A-Z]*)\]$/\1/')
    nerr=$(echo "$out" | grep -c '^error\[')

    [ "$code" = "$exp_code" ] || ok=0
    if [ "$exp_code" = "0" ]; then
        [ "$nerr" -eq 0 ] || ok=0
    elif [ -n "$exp_cat" ]; then
        [ "$first_cat" = "$exp_cat" ] || ok=0
    fi
    if [ -n "$exp_errors" ]; then
        [ "$nerr" = "$exp_errors" ] || ok=0
    fi

    detail="exit=$code/$exp_code"
    [ -n "$exp_cat" ] && detail="$detail cat=${first_cat:-none}/$exp_cat"
    [ -n "$exp_errors" ] && detail="$detail errors=$nerr/$exp_errors"
    record "$name" "$ok" "$detail" "$out"
}

echo "QueryGuard tests using $BIN"

# ---------------- file-based cases ----------------
for group in valid invalid; do
    echo "[$group]"
    for f in "$TEST_DIR/$group"/*.sql; do
        [ -e "$f" ] || continue
        name="$group/$(basename "$f")"
        expect=$(grep -m1 -E '^--[[:space:]]*expect:' "$f" | sed -E 's/^--[[:space:]]*expect:[[:space:]]*//')
        if [ -z "$expect" ]; then
            record "$name" 0 "missing '-- expect:' header" ""
            continue
        fi
        exp_code=$(echo "$expect" | awk '{print $1}')
        exp_cat=$(echo "$expect" | awk '{print $2}')
        exp_errors=$(grep -m1 -E '^--[[:space:]]*errors:' "$f" | sed -E 's/^--[[:space:]]*errors:[[:space:]]*//' | tr -d '[:space:]')
        out=$("$BIN" "$f" 2>&1)
        code=$?
        check_result "$name" "$exp_code" "$exp_cat" "$exp_errors" "$code" "$out"
    done
done

# ---------------- command-line behaviour ----------------
echo "[cli]"
out=$(printf 'SELECT name FROM students;\n' | "$BIN" 2>&1); code=$?
check_result "cli/stdin_valid" 0 "" "" "$code" "$out"

out=$(printf 'SELECT name FROM students;\n' | "$BIN" - 2>&1); code=$?
check_result "cli/stdin_dash" 0 "" "" "$code" "$out"

out=$(printf 'SELECT * FROM students;\r\nselect id from courses;\r\n' | "$BIN" 2>&1); code=$?
check_result "cli/crlf_line_endings" 0 "" "" "$code" "$out"

out=$(printf '' | "$BIN" 2>&1); code=$?
check_result "cli/empty_input" 4 USAGE "" "$code" "$out"

out=$(printf -- '-- only a comment\n' | "$BIN" 2>&1); code=$?
check_result "cli/comment_only_input" 4 USAGE "" "$code" "$out"

out=$("$BIN" "$TEST_DIR/no_such_file.sql" 2>&1); code=$?
check_result "cli/missing_file" 4 USAGE "" "$code" "$out"

out=$("$BIN" --bogus 2>&1); code=$?
check_result "cli/unknown_option" 4 USAGE "" "$code" "$out"

out=$(printf 'SELECT name FROM students;\n' | "$BIN" --tokens 2>&1); code=$?
ok=1
[ "$code" = "0" ] || ok=0
echo "$out" | grep -q 'KEYWORD *SELECT' || ok=0
echo "$out" | grep -q 'IDENTIFIER *IDENT *students' || ok=0
echo "$out" | grep -q 'DELIMITER *SEMICOLON' || ok=0
record "cli/tokens_table" "$ok" "exit=$code, table rows present" "$out"

out=$(printf 'SELECT @ FROM students;\n' | "$BIN" --tokens 2>&1); code=$?
nerr=$(echo "$out" | grep -c '^error\[')
ok=1
[ "$code" = "1" ] || ok=0
[ "$nerr" = "1" ] || ok=0      # reported once, not once per pass
echo "$out" | grep -q 'ERROR *LEX_ERROR *@' || ok=0
record "cli/tokens_error_reported_once" "$ok" "exit=$code errors=$nerr/1" "$out"

out=$("$BIN" --version 2>&1); code=$?
ok=0; [ "$code" = "0" ] && echo "$out" | grep -q '^QueryGuard ' && ok=1
record "cli/version" "$ok" "exit=$code" "$out"

# ---------------- summary ----------------
total=$((pass + fail))
echo
echo "RESULT: $pass/$total passed, $fail failed   (full output: tests/last_run.log)"
[ "$fail" -eq 0 ]
