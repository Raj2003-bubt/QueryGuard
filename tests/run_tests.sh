#!/usr/bin/env bash
# =====================================================================
#  QueryGuard regression tests.      Usage: bash tests/run_tests.sh [binary]
#
#  File tests: every tests/valid/*.sql and tests/invalid/*.sql starts with
#      -- expect: <exit-code> [CATEGORY]      e.g.  -- expect: 2 SYNTAX
#  and may also contain these optional header lines:
#      -- errors: <n>         exact number of "error[...]" lines
#      -- warnings: <n>       exact number of "warning" lines
#      -- at: <line>:<col>    location of the FIRST error
#      -- contains: <text>    output must contain this text (may repeat)
#  A test passes only if every stated expectation holds. When the exit code
#  is 0, no error line may appear at all.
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
        printf '  PASS  %-48s %s\n' "$name" "$detail"
    else
        fail=$((fail + 1))
        printf '  FAIL  %-48s %s\n' "$name" "$detail"
        echo "$output" | sed 's/^/        | /'
    fi
}

# header <file> <key>  -> value of the first "-- key: value" line (trimmed)
header() {
    grep -m1 -E "^--[[:space:]]*$2:" "$1" | sed -E "s/^--[[:space:]]*$2:[[:space:]]*//; s/[[:space:]]+\$//"
}

# check_result <name> <exp_code> <exp_cat> <exp_errors> <exp_warnings> <exp_at>
#              <contains-file-or-empty> <got_code> <output>
check_result() {
    local name="$1" exp_code="$2" exp_cat="$3" exp_errors="$4" exp_warn="$5" exp_at="$6"
    local contains_src="$7" code="$8" out="$9"
    local ok=1 first_cat first_at nerr nwarn detail missing=""

    first_cat=$(echo "$out" | grep -m1 -o '^error\[[A-Z]*\]' | sed -E 's/^error\[([A-Z]*)\]$/\1/')
    first_at=$(echo "$out" | grep -m1 '^error\[' | sed -nE 's/^error\[[A-Z]*\] line ([0-9]+), col ([0-9]+):.*/\1:\2/p')
    nerr=$(echo "$out" | grep -c '^error\[')
    nwarn=$(echo "$out" | grep -c '^warning')

    [ "$code" = "$exp_code" ] || ok=0
    if [ "$exp_code" = "0" ]; then
        [ "$nerr" -eq 0 ] || ok=0
    elif [ -n "$exp_cat" ]; then
        [ "$first_cat" = "$exp_cat" ] || ok=0
    fi
    [ -z "$exp_errors" ] || [ "$nerr" = "$exp_errors" ] || ok=0
    [ -z "$exp_warn" ]   || [ "$nwarn" = "$exp_warn" ] || ok=0
    [ -z "$exp_at" ]     || [ "$first_at" = "$exp_at" ] || ok=0
    if [ -n "$contains_src" ]; then
        while IFS= read -r text; do
            [ -z "$text" ] && continue
            if ! echo "$out" | grep -qF -- "$text"; then
                ok=0
                missing="$missing [missing: $text]"
            fi
        done < <(grep -E '^--[[:space:]]*contains:' "$contains_src" | sed -E 's/^--[[:space:]]*contains:[[:space:]]*//; s/[[:space:]]+$//')
    fi

    detail="exit=$code/$exp_code"
    [ -n "$exp_cat" ]    && detail="$detail cat=${first_cat:-none}/$exp_cat"
    [ -n "$exp_at" ]     && detail="$detail at=${first_at:-none}/$exp_at"
    [ -n "$exp_errors" ] && detail="$detail errors=$nerr/$exp_errors"
    [ -n "$exp_warn" ]   && detail="$detail warnings=$nwarn/$exp_warn"
    detail="$detail$missing"
    record "$name" "$ok" "$detail" "$out"
}

echo "QueryGuard tests using $BIN"

# ---------------- file-based cases ----------------
for group in valid invalid; do
    echo "[$group]"
    for f in "$TEST_DIR/$group"/*.sql; do
        [ -e "$f" ] || continue
        name="$group/$(basename "$f")"
        expect=$(header "$f" expect)
        if [ -z "$expect" ]; then
            record "$name" 0 "missing '-- expect:' header" ""
            continue
        fi
        exp_code=$(echo "$expect" | awk '{print $1}')
        exp_cat=$(echo "$expect" | awk '{print $2}')
        out=$("$BIN" "$f" 2>&1)
        code=$?
        check_result "$name" "$exp_code" "$exp_cat" "$(header "$f" errors)" \
                     "$(header "$f" warnings)" "$(header "$f" at)" "$f" "$code" "$out"
    done
done

# ---------------- command-line behaviour ----------------
echo "[cli]"
# cli_case <name> <exp_code> <exp_cat> <stdin-text> [args...]
cli_case() {
    local name="$1" exp_code="$2" exp_cat="$3" input="$4" out code
    shift 4
    out=$(printf '%b' "$input" | "$BIN" "$@" 2>&1)
    code=$?
    check_result "cli/$name" "$exp_code" "$exp_cat" "" "" "" "" "$code" "$out"
}

cli_case stdin_valid          0 ""    'SELECT name FROM students;\n'
cli_case stdin_dash           0 ""    'SELECT name FROM students;\n' -
cli_case crlf_line_endings    0 ""    'SELECT * FROM students;\r\nselect id from courses\r\n  WHERE credits >= 3;\r\n'
cli_case empty_input          4 USAGE ''
cli_case comment_only_input   4 USAGE '-- only a comment\n'
cli_case unknown_option       4 USAGE '' --bogus
cli_case two_input_files      4 USAGE '' a.sql b.sql

out=$("$BIN" "$TEST_DIR/no_such_file.sql" 2>&1); code=$?
check_result "cli/missing_file" 4 USAGE "" "" "" "" "$code" "$out"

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

out=$(printf "SELECT name FROM students WHERE age > 20 OR dept = 'CSE' AND NOT cgpa < 2.0;\n" | "$BIN" --ast 2>&1); code=$?
ok=1
[ "$code" = "0" ] || ok=0
echo "$out" | grep -q '^AST of statement 1:' || ok=0
echo "$out" | grep -qF -- '`-- OR' || ok=0           # OR is the root of the condition
echo "$out" | grep -qF -- '`-- AND' || ok=0          # AND is nested below OR
echo "$out" | grep -qF -- '`-- NOT' || ok=0
echo "$out" | grep -qF -- 'COMPARE >  (1:37)' || ok=0  # operator location recorded
record "cli/ast_tree_precedence" "$ok" "exit=$code, OR above AND above NOT" "$out"

# M2: the AST of INSERT / UPDATE / DELETE, with source locations.
out=$(printf "INSERT INTO students (id, name) VALUES (7, 'Rahim');\nUPDATE students SET cgpa = 3.5 WHERE id = 7;\nDELETE FROM courses WHERE credits < 2;\n" | "$BIN" --ast 2>&1); code=$?
ok=1
[ "$code" = "0" ] || ok=0
echo "$out" | grep -qF -- 'INSERT  (1:1)' || ok=0
echo "$out" | grep -qF -- '+-- columns: id, name' || ok=0
echo "$out" | grep -qF -- '`-- values  (1:33)' || ok=0
echo "$out" | grep -qF -- "STRING 'Rahim'  (1:44)" || ok=0
echo "$out" | grep -qF -- 'ASSIGN cgpa  (2:21)' || ok=0
echo "$out" | grep -qF -- 'DECIMAL 3.5  (2:28)' || ok=0
echo "$out" | grep -qF -- 'DELETE  (3:1)' || ok=0
echo "$out" | grep -qF -- 'table: courses  (3:13)' || ok=0
record "cli/ast_insert_update_delete" "$ok" "exit=$code, DML trees and locations" "$out"

# M2: the DML keywords are recognised (case-insensitively) by the lexer.
out=$(printf "insert into courses values (1, 'x', 2); update courses set credits = 3; delete from courses;\n" | "$BIN" --tokens 2>&1); code=$?
ok=1
[ "$code" = "0" ] || ok=0
for kw in INSERT INTO VALUES UPDATE SET DELETE; do
    echo "$out" | grep -qE "KEYWORD +$kw " || ok=0
done
record "cli/tokens_dml_keywords" "$ok" "exit=$code, 6 DML keywords" "$out"

# ---------------- M3: more command-line and input edge cases ----------------
# --help and -h print the usage text and exit 0.
out=$("$BIN" --help 2>&1); code=$?
out2=$("$BIN" -h 2>&1); code2=$?
ok=1
[ "$code" = "0" ] && [ "$code2" = "0" ] || ok=0
echo "$out"  | grep -q '^Usage: queryguard' || ok=0
[ "$out" = "$out2" ] || ok=0
record "cli/help_and_h" "$ok" "exit=$code/$code2, same usage text" "$out"

# --tokens and --ast together: token table first, then the tree, then the report.
out=$(printf "DELETE FROM courses WHERE id = 1;\n" | "$BIN" --tokens --ast 2>&1); code=$?
ok=1
[ "$code" = "0" ] || ok=0
echo "$out" | grep -q 'KEYWORD *DELETE' || ok=0
echo "$out" | grep -q '^AST of statement 1:' || ok=0
echo "$out" | grep -qF '[stmt 1] line 1: DELETE -> VALID' || ok=0
record "cli/tokens_and_ast_together" "$ok" "exit=$code, both outputs" "$out"

# No tree is printed for a statement with a syntax error (it never becomes an AST).
out=$(printf "DELETE students;\n" | "$BIN" --ast 2>&1); code=$?
ok=1
[ "$code" = "2" ] || ok=0
echo "$out" | grep -q 'AST of statement' && ok=0
record "cli/ast_not_built_on_syntax_error" "$ok" "exit=$code/2, no tree" "$out"

# A NUL byte in the input is one lexical error, reported with its code.
out=$(printf 'SELECT \000 name FROM students;\n' | "$BIN" 2>&1); code=$?
ok=1
[ "$code" = "1" ] || ok=0
echo "$out" | grep -qF 'error[LEXICAL] line 1, col 8: invalid byte 0x00' || ok=0
[ "$(echo "$out" | grep -c '^error\[')" = "1" ] || ok=0
record "cli/nul_byte_in_input" "$ok" "exit=$code/1, 1 error at 1:8" "$out"

# A directory is not a readable SQL file: usage/input error.
out=$("$BIN" "$TEST_DIR" 2>&1); code=$?
check_result "cli/directory_as_input" 4 USAGE "" "" "" "" "$code" "$out"

cli_case whitespace_only_input 4 USAGE '  \n\t \n\n'
cli_case dml_crlf_line_endings 0 ""    "INSERT INTO courses VALUES (1, 'a', 2);\r\nDELETE FROM courses\r\n  WHERE id = 1;\r\n"

# A long script of INSERT / UPDATE / DELETE statements: all processed, nothing leaks (see make asan).
out=$(for i in $(seq 1 700); do
        echo "INSERT INTO students VALUES ($i, 'S$i', 20, 3.5, 'CSE');"
        echo "UPDATE students SET cgpa = 3.75, dept = 'EEE' WHERE id = $i;"
        echo "DELETE FROM enrollments WHERE student_id = $i AND grade = 'F';"
      done | "$BIN" 2>&1); code=$?
ok=0
[ "$code" = "0" ] && echo "$out" | grep -qF 'Summary: 2100 statements (2100 valid, 0 invalid), 0 errors, 0 warnings -> VALID' && ok=1
record "cli/many_dml_statements_2100" "$ok" "exit=$code" "$(echo "$out" | tail -n 2)"

out=$("$BIN" --schema 2>&1); code=$?
ok=1
[ "$code" = "0" ] || ok=0
echo "$out" | grep -qF 'students(id INTEGER, name TEXT, age INTEGER, cgpa DECIMAL, dept TEXT)' || ok=0
echo "$out" | grep -qF 'courses(id INTEGER, title TEXT, credits INTEGER)' || ok=0
echo "$out" | grep -qF 'enrollments(student_id INTEGER, course_id INTEGER, grade TEXT)' || ok=0
record "cli/schema" "$ok" "exit=$code, 3 tables listed" "$out"

out=$("$BIN" --version 2>&1); code=$?
ok=0; [ "$code" = "0" ] && echo "$out" | grep -q '^QueryGuard ' && ok=1
record "cli/version" "$ok" "exit=$code" "$out"

# Deeply nested parentheses must neither crash nor overflow anything.
deep=$(printf '(%.0s' $(seq 1 300))"age > 1"$(printf ')%.0s' $(seq 1 300))
out=$(printf 'SELECT * FROM students WHERE %s;\n' "$deep" | "$BIN" 2>&1); code=$?
check_result "cli/deep_nesting_300" 0 "" "" "" "" "" "$code" "$out"

# A very long script: 2000 statements are all processed.
out=$(for i in $(seq 1 2000); do echo "SELECT name FROM students WHERE id = $i;"; done | "$BIN" 2>&1); code=$?
ok=0
[ "$code" = "0" ] && echo "$out" | grep -qF 'Summary: 2000 statements (2000 valid, 0 invalid)' && ok=1
record "cli/many_statements_2000" "$ok" "exit=$code" "$(echo "$out" | tail -n 2)"

# ---------------- limits: exactly at the limit passes the lexer, one more fails ----------------
id63=$(printf 'a%.0s' $(seq 1 63)); id64="${id63}a"
cli_case ident_63_chars_accepted_by_lexer 3 SEMANTIC "SELECT $id63 FROM students;\n"   # lexes; unknown column
cli_case ident_64_chars_too_long          1 LEXICAL  "SELECT $id64 FROM students;\n"
s255=$(printf 'x%.0s' $(seq 1 255)); s256="${s255}x"
cli_case string_255_chars_ok   0 ""      "SELECT id FROM students WHERE name = '$s255';\n"
cli_case string_256_chars_long 1 LEXICAL "SELECT id FROM students WHERE name = '$s256';\n"

# Input size: exactly 1 MiB is accepted, one byte more is rejected.
stmt='SELECT id FROM students;'
pad=$(( (1 << 20) - ${#stmt} ))
out=$( { printf '%s' "$stmt"; head -c "$pad" /dev/zero | tr '\0' ' '; } | "$BIN" 2>&1 ); code=$?
check_result "cli/input_exactly_1MiB" 0 "" "" "" "" "" "$code" "$(echo "$out" | tail -n 2)"
out=$( { printf '%s' "$stmt"; head -c "$((pad + 1))" /dev/zero | tr '\0' ' '; } | "$BIN" 2>&1 ); code=$?
check_result "cli/input_over_1MiB" 4 USAGE "" "" "" "" "$code" "$out"

# ---------------- summary ----------------
total=$((pass + fail))
echo
echo "RESULT: $pass/$total passed, $fail failed   (full output: tests/last_run.log)"
[ "$fail" -eq 0 ]
