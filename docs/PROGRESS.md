# QueryGuard — Progress Log

Only observed results are recorded here.

## Stage 0 — Inspect and plan (2026-12-06) — DONE (awaiting approval)

### Files read
- `CLAUDE.md`, `MASTER_PROMPT.md`, `START_HERE.txt`, `docs/GUIDELINE_CHECKLIST.md`
- `docs/PROJECT GUIDELINES.pdf` — both pages read directly (no fallback needed); checklist matches the PDF.
- Skills: `.claude/skills/compiler-design`, `compiler-testing`, `lab-demo-audit` (SKILL.md read manually: the session
  was opened in the parent folder, so they were not auto-registered).

### Environment (observed)
| Item | Result |
|---|---|
| OS | Windows 11 Pro 10.0.22000, x86_64 |
| Shells | PowerShell 5.1; Git Bash (MINGW64/MSYS 3.6.5) |
| flex / bison / gcc / make on Windows PATH | **not found** (also not in msys64, MinGW, CodeBlocks, TDM, Cygwin, GnuWin32, Chocolatey locations) |
| WSL | Ubuntu 24.04.4 LTS, WSL 2, x86_64, project visible at `/mnt/c/...` |
| flex / bison / gcc / make / m4 in WSL | **not installed** (dpkg: no packages) |
| apt candidates in WSL | flex 2.6.4, bison 3.8.2, gcc 13.2, make 4.3 |
| sudo in WSL | needs password (user must run install) |
| Other | Python 3.12, Node.js, git, winget present (not used for the compiler) |

### Blocker
No C compiler / Flex / Bison anywhere. Remedy (run by the user in PowerShell):
```
wsl -d Ubuntu -- sudo apt-get update
wsl -d Ubuntu -- sudo apt-get install -y build-essential flex bison
```

### Decisions (reversible, documented)
- Build with the GNU toolchain in WSL Ubuntu; source stays on the Windows disk.
- Project root = `QueryGuard_Claude_Setup/` (where CLAUDE.md and `.claude/` live).
- AST + separate semantic pass; exit codes 0/1/2/3/4; schema of 3 tables. Full design: `docs/STAGE0_PLAN.md`.

### Toolchain installed by the user (2026-12-06) and verified by `make versions` in WSL
flex 2.6.4 · GNU Bison 3.8.2 · gcc (Ubuntu 13.3.0-6ubuntu2~24.04.1) 13.3.0 (GNU, target x86_64-linux-gnu) ·
GNU Make 4.3 · git 2.43.0. AddressSanitizer/UBSan runtime works.

---

## M0 — Setup and skeleton (2026-12-06) — DONE, verified

### What exists now
| Path | Purpose |
|---|---|
| `Makefile` | configurable `FLEX`/`BISON`/`CC`; targets `all test asan versions clean help`; generated files in `build/` |
| `src/lexer.l` | **complete** token set (7 categories), line/col tracking, lexical errors, `--tokens` table |
| `src/parser.y` | skeleton grammar: `SELECT * / col-list FROM table ;`, statement lists, `error ';'` recovery, `%expect 0` |
| `src/diag.[ch]` | uniform `error[CATEGORY] line L, col C:` diagnostics, hints, warnings, first-error exit code |
| `src/frontend.h` | interface between `main.c` and the generated scanner/parser |
| `src/main.c` | CLI: file or stdin, `--tokens`, `--help`, `--version`; 1 MiB input limit; exit codes 0–4 |
| `tests/run_tests.sh` | asserts exit code + first error category (+ error count) per case; CLI tests |
| `tests/valid`, `tests/invalid` | 3 valid + 8 invalid M0 smoke cases |
| `scripts/verify_m0.sh` | reproduces the whole M0 verification and writes `docs/evidence/m0_*.log` |
| `.gitignore`, `.gitattributes` | ignore generated files; force LF line endings |

### Verified results (observed, WSL Ubuntu 24.04, 2026-12-06 20:30 +06)
| Check | Command | Result |
|---|---|---|
| Clean build | `make clean && make` | exit 0, **0 compiler warnings** with `-Wall -Wextra -Wpedantic -Wshadow -Wstrict-prototypes` |
| Grammar conflicts | `bison -Wall` + `%expect 0`, `build/parser.output` | **0 conflicts** |
| Regression tests | `make test` | **21/21 passed** |
| Sanitizers | `make asan` (ASan + UBSan + LeakSanitizer) | **21/21 passed, no sanitizer reports** |
| Incremental build | `make` after build | "Nothing to be done" |
Evidence: `docs/evidence/m0_build.log`, `m0_tests.log`, `m0_asan.log`.

### Bugs found and fixed during M0
1. "syntax OK" could print before the `;` was seen → message moved to the `statement` rule (after `;`).
2. One non-ASCII character (e.g. Bangla `ক`, 3 UTF-8 bytes) gave 3 errors → UTF-8 sequence rule, now 1 error
   (regression test `invalid/m0_08_lex_non_ascii_char.sql`).
3. Sanitizer failures could be masked when a test expects exit 1 → ASan/UBSan/LSan now exit 99.

### Known limitations at M0 (intentional, to be removed in M1/M2)
- Grammar accepts only `SELECT ... FROM table ;` — WHERE/INSERT/UPDATE/DELETE give syntax errors for now.
- No AST and no semantic checks yet: `SELECT * FROM no_such_table;` is accepted at M0.
- Column numbers count bytes; text after a multi-byte UTF-8 string shows a larger column. Tabs count as 1.
- A lexical error that swallows the `;` (unterminated string) stops error recovery at end of input.

### Git
Repository initialised (`main` branch, local only, `core.fileMode=false`, `core.autocrlf=false`).
M0 checkpoint committed after the user configured their own git identity (Claude did not set or invent one).

### Next steps (M1)
AST (`ast.[ch]`), schema (`schema.[ch]`), semantic pass (`semantic.[ch]`); `WHERE` with comparisons;
checks S1 unknown table, S2 unknown column, S3 comparison type compatibility; `--ast`; semantic test cases.
