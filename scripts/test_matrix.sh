#!/usr/bin/env bash
# =====================================================================
#  Generates docs/TEST_MATRIX.md from a FRESH run (never from old logs).
#  Usage (WSL/Linux):  make && bash scripts/test_matrix.sh [label]      (label default: m3)
#
#  * "Expected" comes from each test's own header lines (-- expect/errors/warnings/at).
#  * "Actual"   comes from running ./queryguard on the test right now.
#  * "Result"   is the verdict of tests/run_tests.sh for that test (same run).
#  * Memory-safety rows are read from docs/evidence/<label>_asan.log,
#    <label>_sanitizers.log and <label>_robustness.log (run verify.sh / qa.sh first).
# =====================================================================
set -u
cd "$(dirname "$0")/.."
LABEL="${1:-m3}"
BIN=./queryguard
OUT=docs/TEST_MATRIX.md
EV=docs/evidence
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

[ -x "$BIN" ] || { echo "test_matrix: run 'make' first" >&2; exit 1; }
bash tests/run_tests.sh "$BIN" > "$TMP/runner.out" 2>&1
runner_rc=$?
verdict() { awk -v n="$1" '$1 ~ /^(PASS|FAIL)$/ && $2 == n { print $1; exit }' "$TMP/runner.out"; }
detail()  { awk -v n="$1" '$1 ~ /^(PASS|FAIL)$/ && $2 == n { $1 = ""; $2 = ""; sub(/^ +/, ""); print; exit }' "$TMP/runner.out"; }
hdr()     { grep -m1 -E "^--[[:space:]]*$2:" "$1" | sed -E "s/^--[[:space:]]*$2:[[:space:]]*//; s/[[:space:]]+\$//"; }
cell()    { sed -e 's/|/\\|/g'; }           # escape table separators

# SQL text of a test file: non-header lines, newlines shown as " ⏎ ", long inputs shortened.
sql_of() {
    grep -vE '^--' "$1" | sed -E 's/[[:space:]]+$//' | grep -v '^$' \
      | awk 'BEGIN { ORS = "" } { if (NR > 1) print " ⏎ "; print }' \
      | awk '{ if (length($0) > 150) print substr($0, 1, 147) "…"; else print }' | cell
}

# feature name from the file name: m2_s03_insert_too_few_values.sql -> "insert too few values"
feature_of() {
    basename "$1" .sql | sed -E 's/^m[0-9]+_([a-z][0-9]+|[0-9]+)_//; s/_/ /g'
}

pass_n=0; fail_n=0
# file_rows <title> <id prefix> <filter: VALID|LEXICAL|SYNTAX|SEMANTIC> <module>
file_rows() {
    local title="$1" prefix="$2" want="$3" module="$4" i=0 f
    echo
    echo "## $title"
    echo
    echo "| ID | Feature / module | Input SQL | Expected | Actual | Result | Category | Evidence |"
    echo "|---|---|---|---|---|---|---|---|"
    for f in tests/valid/*.sql tests/invalid/*.sql; do
        local exp code cat
        exp=$(hdr "$f" expect); code=${exp%% *}; cat=$(echo "$exp" | awk '{print $2}')
        [ "$code" = "0" ] && cat=VALID
        [ "$cat" = "$want" ] || continue
        i=$((i + 1))
        local group name out acode aerr awarn afirst aat amsg e v
        group=$(basename "$(dirname "$f")"); name="$group/$(basename "$f")"
        out=$("$BIN" "$f" 2>&1); acode=$?
        aerr=$(echo "$out" | grep -c '^error\[')
        awarn=$(echo "$out" | grep -c '^warning')
        afirst=$(echo "$out" | grep -m1 -o '^error\[[A-Z]*\]' | sed -E 's/^error\[([A-Z]*)\]$/\1/')
        aat=$(echo "$out" | grep -m1 '^error\[' | sed -nE 's/^error\[[A-Z]*\] line ([0-9]+), col ([0-9]+):.*/\1:\2/p')
        amsg=$(echo "$out" | grep -m1 -E '^(error\[|warning)' | sed -E 's/^error\[[A-Z]*\] line [0-9]+, col [0-9]+: //; s/^warning line [0-9]+, col [0-9]+: /warning: /' | cut -c1-90 | cell)
        e="exit $code"
        [ "$code" != "0" ] && e="$e $cat"
        [ -n "$(hdr "$f" errors)" ]   && e="$e, $(hdr "$f" errors) error(s)"
        [ -n "$(hdr "$f" warnings)" ] && e="$e, $(hdr "$f" warnings) warning(s)"
        [ -n "$(hdr "$f" at)" ]       && e="$e, first at $(hdr "$f" at)"
        [ "$(grep -c '^-- *contains:' "$f")" -gt 0 ] && e="$e; $(grep -c '^-- *contains:' "$f") text check(s)"
        local a="exit $acode"
        [ -n "$afirst" ] && a="$a $afirst"
        a="$a, $aerr error(s), $awarn warning(s)"
        [ -n "$aat" ] && a="$a, first at $aat"
        [ -n "$amsg" ] && a="$a: *$amsg*"
        v=$(verdict "$name"); [ -z "$v" ] && v="NOT RUN"
        [ "$v" = "PASS" ] && pass_n=$((pass_n + 1)) || fail_n=$((fail_n + 1))
        printf '| %s-%02d | %s — %s | `%s` | %s | %s | **%s** | %s | `tests/%s` |\n' \
            "$prefix" "$i" "$(feature_of "$f")" "$module" "$(sql_of "$f")" "$e" "$a" "$v" "$cat" "$name"
    done
}

# cli_rows <title> <id prefix> <names...>   (description table below)
declare -A DESC=(
  [stdin_valid]="SQL read from standard input"
  [stdin_dash]="'-' as file name means standard input"
  [crlf_line_endings]="Windows CRLF line endings (SELECT script)"
  [dml_crlf_line_endings]="Windows CRLF line endings (INSERT/DELETE script)"
  [empty_input]="empty input"
  [comment_only_input]="input with only a comment"
  [whitespace_only_input]="input with only spaces, tabs, newlines"
  [unknown_option]="unknown option --bogus"
  [two_input_files]="two input files given"
  [missing_file]="input file does not exist"
  [directory_as_input]="a directory given as the input file"
  [tokens_table]="--tokens prints category, token and lexeme"
  [tokens_error_reported_once]="--tokens: a lexical error is reported once, not twice"
  [tokens_dml_keywords]="--tokens: INSERT INTO VALUES UPDATE SET DELETE are keywords (any case)"
  [tokens_and_ast_together]="--tokens and --ast in one run"
  [ast_tree_precedence]="--ast: OR above AND above NOT, operator locations"
  [ast_insert_update_delete]="--ast: INSERT/UPDATE/DELETE trees with locations"
  [ast_not_built_on_syntax_error]="--ast: no tree for a statement with a syntax error"
  [help_and_h]="--help and -h print the same usage text"
  [schema]="--schema lists the 3 predefined tables"
  [version]="--version"
  [nul_byte_in_input]="NUL byte inside the input"
  [deep_nesting_300]="WHERE nested in 300 pairs of parentheses"
  [many_statements_2000]="2000 SELECT statements in one script"
  [many_dml_statements_2100]="2100 INSERT/UPDATE/DELETE statements in one script"
  [ident_63_chars_accepted_by_lexer]="identifier of exactly 63 characters (limit)"
  [ident_64_chars_too_long]="identifier of 64 characters (one over the limit)"
  [string_255_chars_ok]="string of exactly 255 characters (limit)"
  [string_256_chars_long]="string of 256 characters (one over the limit)"
  [input_exactly_1MiB]="input of exactly 1 MiB (limit)"
  [input_over_1MiB]="input of 1 MiB + 1 byte"
)
cli_rows() {
    local title="$1" prefix="$2" i=0 n; shift 2
    echo
    echo "## $title"
    echo
    echo "| ID | Feature / module | Input | Checked by the runner: actual/expected | Result | Category (expected exit) | Evidence |"
    echo "|---|---|---|---|---|---|---|"
    for n in "$@"; do
        i=$((i + 1))
        local v d ecode cat
        v=$(verdict "cli/$n"); [ -z "$v" ] && v="NOT RUN"
        d=$(detail "cli/$n" | cell)
        # "exit=A/B" = actual A, expected B; a single "exit=A" is a check that requires exactly A.
        ecode=$(echo "$d" | sed -nE 's/^exit=([0-9]+)\/([0-9]+).*/\2/p')
        [ -z "$ecode" ] && ecode=$(echo "$d" | sed -nE 's/^exit=([0-9]+).*/\1/p')
        case "$ecode" in 0) cat=VALID ;; 1) cat=LEXICAL ;; 2) cat=SYNTAX ;; 3) cat=SEMANTIC ;; 4) cat=USAGE ;; *) cat="?" ;; esac
        [ "$v" = "PASS" ] && pass_n=$((pass_n + 1)) || fail_n=$((fail_n + 1))
        printf '| %s-%02d | %s — main.c / CLI | %s | %s | **%s** | %s (%s) | `tests/run_tests.sh` (`cli/%s`) |\n' \
            "$prefix" "$i" "$n" "${DESC[$n]:-?}" "$d" "$v" "$cat" "$ecode" "$n"
    done
}

{
    echo "# QueryGuard — Test Matrix"
    echo
    echo "Generated by \`bash scripts/test_matrix.sh $LABEL\` on $(date '+%Y-%m-%d %H:%M %Z') from a fresh run of"
    echo "\`$("$BIN" --version)\` (WSL $(uname -r | cut -d- -f1), $(gcc --version | head -n 1)). Do not edit by hand."
    echo
    echo "* **Expected** = the test's own header lines, written by hand from the SQL text before running."
    echo "* **Actual** = what the program printed in this run (exit code, first error category, counts,"
    echo "  first error location, first message). **Result** = verdict of \`tests/run_tests.sh\` in the same run,"
    echo "  which also checks every \`-- contains:\` text."
    echo "* Input SQL: header comments removed; \` ⏎ \` marks a line break; very long inputs are shortened (…)."
    echo "* Categories: VALID (exit 0, warnings allowed), LEXICAL (exit 1), SYNTAX (exit 2), SEMANTIC (exit 3), USAGE (exit 4)."
    file_rows "1. Valid SQL"       V VALID    "parser + semantic"
    file_rows "2. Lexical errors"  L LEXICAL  "lexer.l"
    file_rows "3. Syntax errors"   X SYNTAX   "parser.y"
    file_rows "4. Semantic errors" S SEMANTIC "semantic.c / schema.c"
    cli_rows "5. Command-line tests (options, input handling, exit codes)" C \
        stdin_valid stdin_dash unknown_option two_input_files missing_file tokens_table \
        tokens_error_reported_once tokens_dml_keywords tokens_and_ast_together ast_tree_precedence \
        ast_insert_update_delete ast_not_built_on_syntax_error help_and_h schema version
    cli_rows "6. Edge cases (limits, unusual input, volume)" E \
        empty_input comment_only_input whitespace_only_input directory_as_input nul_byte_in_input \
        crlf_line_endings dml_crlf_line_endings ident_63_chars_accepted_by_lexer ident_64_chars_too_long \
        string_255_chars_ok string_256_chars_long input_exactly_1MiB input_over_1MiB deep_nesting_300 \
        many_statements_2000 many_dml_statements_2100
    echo
    echo "Edge cases inside the file tests above include: comments and line breaks between tokens"
    echo "(\`m3_01\`), \`''''\` and non-ASCII strings (\`m3_02\`), \`NOT NOT\` and \`!=\` (\`m3_03\`), warnings with exit 0"
    echo "(\`m3_04\`), missing \`;\` at end of input (\`m3_x04\`), keyword-prefixed identifiers (\`m3_s01\`),"
    echo "keyword used as a table name (\`m3_x01\`), empty \`VALUES ()\` and \`()\` (\`m2_x03\`, \`m3_x03\`),"
    echo "a last statement without \`;\` after an error is still counted (\`m4_x01\`, \`m4_l01\`, regression tests of the M4 fix)."

    echo
    echo "## 7. Memory-safety tests"
    echo
    echo "| ID | Run | Configuration | Result (from the evidence log) | Evidence |"
    echo "|---|---|---|---|---|"
    m=0
    row() { m=$((m + 1)); printf '| M-%02d | %s | %s | %s | `%s` |\n' "$m" "$1" "$2" "$(echo "$3" | cell)" "$4"; }
    if [ -f "$EV/${LABEL}_asan.log" ]; then
        row "full test suite (\`make asan\`)" "ASan + UBSan + LSan, findings exit 99" \
            "$(grep -m1 '^RESULT' "$EV/${LABEL}_asan.log"); sanitizer reports: $(tail -n 1 "$EV/${LABEL}_asan.log")" "$EV/${LABEL}_asan.log"
    fi
    if [ -f "$EV/${LABEL}_sanitizers.log" ]; then
        while IFS= read -r l; do row "canary (deliberate bug)" "$(echo "$l" | awk '{print $2}' | tr -d :)" "$l" "$EV/${LABEL}_sanitizers.log"; done \
            < <(grep '^canary' "$EV/${LABEL}_sanitizers.log")
        while IFS=$'\t' read -r t r; do
            row "full test suite, one sanitizer" "$t" "$(echo "$r" | sed 's/^ *//')" "$EV/${LABEL}_sanitizers.log"
        done < <(awk '/^== /{t=substr($0,4)} /^   RESULT/{r=$0} /^   sanitizer reports/{print t "\t" r "; " substr($0,4)}' "$EV/${LABEL}_sanitizers.log")
    fi
    if [ -f "$EV/${LABEL}_robustness.log" ]; then
        row "robustness: truncated test files, token soups, random bytes" "ASan + UBSan + LSan, 5 s limit per run" \
            "$(grep -E '^runs:' "$EV/${LABEL}_robustness.log"); $(grep -E '^exit-code' "$EV/${LABEL}_robustness.log")" "$EV/${LABEL}_robustness.log"
    fi

    echo
    echo "## Totals"
    echo
    echo "File and command-line tests in this matrix: **$((pass_n + fail_n))**, passed **$pass_n**, failed **$fail_n**."
    echo "Runner summary of the same run: \`$(grep '^RESULT' "$TMP/runner.out" | sed 's/   (full.*//')\`."
} > "$OUT"

echo "wrote $OUT: $((pass_n + fail_n)) tests, $pass_n passed, $fail_n failed (runner exit $runner_rc)"
[ "$fail_n" -eq 0 ] && [ "$runner_rc" -eq 0 ]
