#!/usr/bin/env bash
# Pre-commit / pre-push audit: run in WSL/Linux from anywhere in the repo.
#   bash scripts/audit_repo.sh
# Checks the files that WOULD be committed (tracked + staged) for:
#   1. credentials / secrets      2. generated or binary files
#   3. email addresses             4. CRLF line endings / whitespace errors
# Exits 1 if anything needs attention. Review every hit; false positives
# (e.g. the C variable name `token`) are listed so a human can judge them.
set -u
cd "$(git rev-parse --show-toplevel)" || exit 1
problems=0

echo "== 1. secret patterns (tracked + staged files)"
hits=$(git grep --cached -nIE \
    '(ghp_|gho_|ghs_|ghu_|github_pat_)[A-Za-z0-9_]{20,}|AKIA[0-9A-Z]{16}|-----BEGIN [A-Z ]*PRIVATE KEY|xox[baprs]-[A-Za-z0-9-]+|sk-[A-Za-z0-9]{20,}|(api[_-]?key|secret|passw(or)?d|access[_-]?token)[[:space:]]*[:=][[:space:]]*["'"'"'][^"'"'"']{6,}' \
    -- . ':!scripts/audit_repo.sh' 2>/dev/null)
if [ -n "$hits" ]; then echo "$hits"; problems=1; else echo "none"; fi

echo "== 2. generated / binary files"
gen=$(git ls-files --cached | grep -E '(^|/)(build|build-asan)/|\.(o|a|so|exe|out|zip|tar|gz)$|(^|/)queryguard(-asan)?$|last_run\.log$|\.env$|settings\.local\.json$')
if [ -n "$gen" ]; then echo "$gen"; problems=1; else echo "none"; fi
git ls-files --cached | while read -r f; do
    [ -f "$f" ] && file -b --mime "$f" | grep -q 'charset=binary' && echo "binary (review): $f"
done

echo "== 3. email addresses in file contents"
mails=$(git grep --cached -nIoE '[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}' -- . ':!scripts/audit_repo.sh' \
        | grep -vE 'noreply@anthropic\.com|users\.noreply\.github\.com|you@example\.com')
if [ -n "$mails" ]; then echo "$mails"; problems=1; else echo "none"; fi

echo "== 4. line endings / whitespace in staged changes"
crlf=$(git ls-files --cached --eol | grep -E '^i/crlf' )
if [ -n "$crlf" ]; then echo "$crlf"; problems=1; else echo "no CRLF in index"; fi
git diff --cached --check -- . ':!docs/evidence' || problems=1

echo "== commit identity that will be used: $(git config user.name) <$(git config user.email)>"
[ "$problems" -eq 0 ] && echo "AUDIT: CLEAN" || echo "AUDIT: REVIEW THE ITEMS ABOVE"
exit "$problems"
