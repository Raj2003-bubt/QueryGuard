#!/usr/bin/env bash
# Checks the M4 documentation against the real program.
#   bash scripts/doc_check.sh [label]          writes docs/evidence/<label>_docs.log
# 1. Every "$ command" line inside a ``` block of the documents below is run from the project root,
#    and the lines after it (up to the next "$ " line or the end of the block) must equal the real
#    output (stdout + stderr). The only allowed shortening: the final blank line + "Summary:" line
#    may be left out (the documents say where they do this).
# 2. Every relative Markdown link [text](path) in README.md and docs/*.md must point to an existing file.
set -u
cd "$(dirname "$0")/.."
LABEL="${1:-current}"
LOG=docs/evidence/${LABEL}_docs.log
DOCS="docs/ARCHITECTURE.md docs/LEXER_GUIDE.md docs/PARSER_GUIDE.md docs/SEMANTIC_ANALYSIS_GUIDE.md
      docs/DEMO_GUIDE.md docs/DEMO_SCRIPT.md docs/TEAM_ROLES.md docs/VIVA_QUESTIONS.md docs/PRACTICE_EXERCISES.md"
[ -x ./queryguard ] || { echo "build first: make"; exit 1; }
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
mkdir -p docs/evidence
: > "$LOG"
pass=0; fail=0

# strip trailing empty lines from a file (in place)
trim() { sed -i -e :a -e '/^\n*$/{$d;N;ba' -e '}' "$1"; }

for doc in $DOCS; do
    rm -f "$TMP"/case.*
    awk -v dir="$TMP" -v doc="$doc" '
        /^```/ { fence = !fence; if (!fence) cur = ""; next }
        fence && /^\$ / { n++; cur = sprintf("%s/case.%03d", dir, n)
                          print substr($0, 3) > (cur ".cmd"); printf "" > (cur ".exp")
                          print doc ":" NR > (cur ".where"); next }
        fence && cur != "" { print >> (cur ".exp") }
    ' "$doc"
    for c in "$TMP"/case.*.cmd; do
        [ -e "$c" ] || continue
        base=${c%.cmd}
        cmd=$(cat "$c"); where=$(cat "$base.where")
        bash -c "$cmd" > "$base.act" 2>&1
        trim "$base.exp"; trim "$base.act"
        head -n -1 "$base.act" > "$base.short"; trim "$base.short"
        if cmp -s "$base.exp" "$base.act"; then
            verdict="PASS (exact)"
        elif tail -n 1 "$base.act" | grep -q '^Summary:' && cmp -s "$base.exp" "$base.short"; then
            verdict="PASS (Summary line left out)"
        else
            verdict="FAIL"
        fi
        case "$verdict" in PASS*) pass=$((pass + 1)) ;; *) fail=$((fail + 1)) ;; esac
        {
            echo "== $where: $verdict"
            echo "\$ $cmd"
            [ "$verdict" = FAIL ] && diff "$base.exp" "$base.act" | sed 's/^/   /'
        } >> "$LOG"
        [ "$verdict" = FAIL ] && echo "FAIL $where: $cmd"
    done
done
echo "examples: $pass passed, $fail failed" | tee -a "$LOG"

links_bad=0; links_n=0
for f in README.md docs/*.md; do
    d=$(dirname "$f")
    while IFS= read -r target; do
        links_n=$((links_n + 1))
        t=${target%%#*}
        [ -z "$t" ] && continue
        if [ ! -e "$d/$t" ]; then
            echo "BROKEN LINK in $f: $target" | tee -a "$LOG"; links_bad=$((links_bad + 1))
        fi
    done < <(grep -oE '\]\([^)[:space:]]+\)' "$f" | sed -E 's/^\]\((.*)\)$/\1/' | grep -vE '^(https?:|mailto:|#)')
done
echo "links: $links_n checked, $links_bad broken" | tee -a "$LOG"
[ "$fail" -eq 0 ] && [ "$links_bad" -eq 0 ] && echo "DOCS: PASS" | tee -a "$LOG" || { echo "DOCS: FAIL" | tee -a "$LOG"; exit 1; }
