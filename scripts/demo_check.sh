#!/usr/bin/env bash
# Runs every command of the lab demonstration (docs/DEMO_GUIDE.md, docs/DEMO_SCRIPT.md)
# against the real executable and compares it with the recorded output.
#   bash scripts/demo_check.sh [label]      check; writes docs/evidence/<label>_demo.log
#   bash scripts/demo_check.sh --record     (re)write examples/expected/*.txt from real runs
# Each case: name | expected exit status (chosen by hand) | the exact command shown in the docs.
# A case passes when the exit status matches AND the output (stdout + stderr, in order)
# is identical to examples/expected/<name>.txt.
set -u
cd "$(dirname "$0")/.."
EXP=examples/expected
MODE=check
LABEL=current
[ "${1:-}" = "--record" ] && MODE=record || LABEL="${1:-current}"

CASES='
v1_select_star|0|echo "SELECT * FROM students;" | ./queryguard
v2_select_columns|0|echo "SELECT name, cgpa FROM students;" | ./queryguard
v3_select_where|0|echo "SELECT name, dept FROM students WHERE cgpa >= 3.5 AND dept = '"'"'CSE'"'"';" | ./queryguard
v4_insert|0|echo "INSERT INTO students (id, name, age, cgpa, dept) VALUES (7, '"'"'Rahim'"'"', 21, 3.75, '"'"'CSE'"'"');" | ./queryguard
v5_update|0|echo "UPDATE students SET cgpa = 3.9 WHERE id = 7;" | ./queryguard
v6_delete|0|echo "DELETE FROM enrollments WHERE grade = '"'"'F'"'"';" | ./queryguard
v7_valid_file|0|./queryguard examples/demo_valid.sql
i1_invalid_character|1|echo "SELECT name FROM students WHERE age > 20 & cgpa > 3.0;" | ./queryguard
i2_missing_semicolon|2|echo "SELECT * FROM students" | ./queryguard
i3_malformed_sql|2|echo "SELECT name FROM WHERE age > 20;" | ./queryguard
i4_unknown_table|3|echo "SELECT * FROM student;" | ./queryguard
i5_unknown_column|3|echo "SELECT name, gpa FROM students;" | ./queryguard
i6_type_mismatch|3|echo "SELECT name FROM students WHERE dept = 3;" | ./queryguard
i7_insert_value_count|3|echo "INSERT INTO courses VALUES (5, '"'"'Compilers'"'"');" | ./queryguard
i8_insert_value_type|3|echo "INSERT INTO students (id, name) VALUES ('"'"'7'"'"', '"'"'Rahim'"'"');" | ./queryguard
i9_update_without_where|0|echo "UPDATE students SET cgpa = 4.0;" | ./queryguard
i10_delete_without_where|0|echo "DELETE FROM enrollments;" | ./queryguard
i11_invalid_file|1|./queryguard examples/demo_invalid.sql
f1_tokens|0|echo "SELECT name FROM students WHERE cgpa >= 3.5;" | ./queryguard --tokens
f2_ast_precedence|0|echo "SELECT * FROM students WHERE age > 1 OR age < 2 AND id = 3;" | ./queryguard --ast
f3_ast_update|0|echo "UPDATE students SET cgpa = 3.9, dept = '"'"'EEE'"'"' WHERE id = 7;" | ./queryguard --ast
f4_schema|0|./queryguard --schema
f5_help|0|./queryguard --help
f6_version|0|./queryguard --version
f7_lexical_tokens|1|echo "SELECT 12abc, \"x\" FROM students;" | ./queryguard --tokens
f8_unsupported_join|2|echo "SELECT name FROM students JOIN courses;" | ./queryguard
f9_no_input_file|4|./queryguard missing.sql
'

[ -x ./queryguard ] || { echo "build first: make"; exit 1; }
mkdir -p "$EXP" docs/evidence
pass=0; fail=0; n=0
LOG=docs/evidence/${LABEL}_demo.log
[ "$MODE" = check ] && : > "$LOG"

while IFS='|' read -r name want cmd; do
    [ -z "$name" ] && continue
    n=$((n + 1))
    out=$(bash -c "$cmd" 2>&1); got=$?
    if [ "$MODE" = record ]; then
        printf '%s\n' "$out" > "$EXP/$name.txt"
        printf '%-26s exit %s (expected %s)\n' "$name" "$got" "$want"
        continue
    fi
    if [ "$got" = "$want" ] && [ "$out" = "$(cat "$EXP/$name.txt" 2>/dev/null)" ]; then
        verdict=PASS; pass=$((pass + 1))
    else
        verdict=FAIL; fail=$((fail + 1))
    fi
    {
        echo "== $name: $verdict (exit $got, expected $want)"
        echo "\$ $cmd"
        printf '%s\n' "$out"
        echo
    } >> "$LOG"
    printf '%-26s %s (exit %s)\n' "$name" "$verdict" "$got"
done <<< "$CASES"

if [ "$MODE" = check ]; then
    echo "DEMO: $pass/$n passed, $fail failed" | tee -a "$LOG"
    [ "$fail" -eq 0 ]
fi
