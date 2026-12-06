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

---

## M1 — SELECT, WHERE, AST, schema, semantic analysis (2026-12-06) — DONE, verified

### What was added
| Path | Purpose |
|---|---|
| `src/ast.[ch]` | AST: `Stmt`, `Expr` (column, literal, compare, AND/OR/NOT), `IdentList`; constructors, `stmt_free`, inline and tree printers |
| `src/schema.[ch]` | predefined schema = symbol table (3 tables, 11 columns, INTEGER/DECIMAL/TEXT); case-insensitive look-up; edit-distance "did you mean" |
| `src/semantic.[ch]` | S1 unknown table, S2 unknown column, S3 comparison type compatibility; W1 duplicate column, W2 constant condition; report for valid statements |
| `src/parser.y` | `SELECT */cols FROM t [WHERE cond]`; AND/OR/NOT/parentheses with precedence; typed `%union`; `%destructor` for every heap type; LAC for exact "expecting" lists; hint for unsupported SQL words |
| `src/lexer.l` | unterminated string gives back a swallowed `;` (`yyless`) so recovery continues |
| `src/main.c` | `--ast`, `--schema`; driver hook `driver_handle_statement`; valid/invalid counts; exact-1 MiB input accepted |
| `tests/run_tests.sh` | new assertions: `-- at: L:C`, `-- warnings: N`, `-- contains: text`; CLI, limit and stress tests |
| `tests/valid` `tests/invalid` | +14 valid, +36 invalid M1 cases (13 semantic, 19 syntax, 4 lexical) |
| `scripts/verify.sh` | replaces `verify_m0.sh`; counts warnings/conflicts; writes `docs/evidence/<label>_*.log` |
| `docs/COMPLIANCE.md`, `docs/EXERCISES.md` | requirement-to-evidence audit; one hands-on exercise per member |

Plan deviation (documented): AND/OR/NOT and parentheses were planned for M2 but are done in M1, because
they belong to WHERE and add no conflicts.

### Verified results (observed, WSL Ubuntu 24.04; `bash scripts/verify.sh m1`)
| Check | Result |
|---|---|
| Clean build | exit 0, **0 warnings** (`-Wall -Wextra -Wpedantic -Wshadow -Wstrict-prototypes`) |
| Grammar | **0 conflicts** (`%expect 0`); 29 productions, 12 non-terminals, 45 LALR states (`build/parser.output`) |
| `make test` | **82/82 passed** — 17 valid files, 44 invalid files, 21 CLI tests |
| `make asan` (ASan + UBSan + LSan) | **82/82 passed, no sanitizer reports** |
| Test-runner self-check | 4 deliberately wrong expectations planted in a copy → exactly those 4 FAIL (runner does catch errors) |
| README example | compared byte-for-byte with real output: identical |
| Student exercises | all 3 dry-run on temporary copies; work as documented (see below) |
Evidence: `docs/evidence/m1_build.log`, `m1_tests.log`, `m1_asan.log`.

### Problems found and fixed during M1
1. "expecting" lists were incomplete (e.g. `ORDER BY` said `expecting ';'` though `WHERE` is also valid) —
   caused by LALR default reductions; fixed with `%define parse.lac full`; exact messages now asserted in tests.
2. An unterminated string swallowed the following `;`, so the next statement was lost — fixed with `yyless`
   (test `m1_l04` shows statement 2 is still checked).
3. Input of exactly 1 MiB was rejected (off-by-one) — fixed; boundary tests at 1 MiB and 1 MiB + 1.
4. `%right NOT` would be flagged by `bison -Wall` as useless associativity — changed to `%precedence NOT`.
5. Exercise C first used a table name (`teachers`) that existing tests use as an *unknown* table — renamed
   to `departments`; the clash is kept as a bonus question.
6. Two hand-computed expectations of mine were wrong before running (an AST column, an exercise column) —
   recounted from the SQL text, not copied from program output.

### Known limitations after M1
- INSERT / UPDATE / DELETE not implemented yet (M2) — currently syntax errors.
- Not supported (documented, rejected with an error): JOIN, ORDER BY, GROUP BY, LIMIT, DISTINCT, AS, NULL,
  IS NULL, LIKE, IN, BETWEEN, arithmetic, functions, sub-queries, chained comparisons, empty statements `;;`.
- A minus sign must touch the digits (`-5`); `- 5` is a lexical error (no arithmetic in the language).
- Numeric literals are not range-checked (no evaluation); `99999999999999999999` is an INTEGER literal.
- After a lexical or syntax error the rest of that statement is skipped, so further mistakes in the
  *same* statement are not reported (later statements are).
- Column numbers count bytes (multi-byte UTF-8 shifts later columns); a tab counts as 1 column.
- Deep nesting tested to 300 parentheses; extreme depth is limited by Bison's default stack (10000).

---

## GitHub integration (2026-12-06) — DONE, verified

| Item | Verified result |
|---|---|
| Local repo root | `QueryGuard_Claude_Setup/` (the parent `QueryGuard/` folder is not a repo) |
| History (before the email rewrite) | 2 commits: `298c386e6836c4a0d09c65caf555e6ccac8684b4` (M0), `4a89d86513b12cbcb005e4e16b4112d8c28d7163` (M1) |
| GitHub CLI | `gh` 2.106.1 on Windows; `gh auth status` → logged in as **Raj2003-bubt** (keyring, scope `repo`); `gh api user --jq .login` → `Raj2003-bubt` |
| Pre-push audit | no secrets in any commit (only false positives: the C identifier `token`); no generated/binary files except the course PDF; no email addresses in file contents |
| Repository | `Raj2003-bubt/QueryGuard` did not exist → created **PUBLIC** with `gh repo create` |
| Remote | `origin` = `https://github.com/Raj2003-bubt/QueryGuard.git`; `main` tracks `origin/main` |
| Push | `git push -u origin main` (no force) → `* [new branch] main -> main`, exit 0 |
| Verification (at that time) | `git ls-remote origin refs/heads/main` = local `HEAD` = `4a89d86…7163`; GitHub API lists both commits on `main`; 97 files remote = 97 tracked locally; no generated files remote; page and raw README load **without authentication** (HTTP 200) |

Decisions by the user (2026-12-06): push M0/M1 unchanged (their author email is in those two commits and is
also public on their GitHub profile — no history rewrite; superseded later the same day, see
*Commit-email privacy rewrite* below); keep the course PDF in the public repo.
Future commits use the repo-local noreply email `181756858+Raj2003-bubt@users.noreply.github.com`.
Workflow: `CLAUDE.md` (mandatory rules), `docs/GITHUB_WORKFLOW.md` (procedure), `scripts/audit_repo.sh` (pre-commit audit).

---

## Commit-email privacy rewrite (2026-12-06) — user-approved (Option A), verified

M0 and M1 carried the user's personal email. With the user's explicit approval, only their author/committer
email was changed to `181756858+Raj2003-bubt@users.noreply.github.com`; the workflow commit was re-parented.
Verified before the push: identical file trees, messages, names, dates and order; old email in 0 commits.
Backup of the original history: `QueryGuard_history_backup_pre_email_rewrite.bundle` (outside the
repository, never pushed; passed `git bundle verify`).

| Commit | Old SHA | New SHA |
|---|---|---|
| M0 | `298c386e6836c4a0d09c65caf555e6ccac8684b4` | `a5ca616b72001bc819df20fbf89e118da55a2438` |
| M1 | `4a89d86513b12cbcb005e4e16b4112d8c28d7163` | `33254966d1da3df9f8f98564a737bef5f4e7fc35` |
| workflow | `fe4c1f3221da59e4eadfcc0121dccea6b64a26d9` | `ec3f788d9dc294b808dc746506228fc09e3163af` |

Pushed with `git push --force-with-lease=refs/heads/main:fe4c1f3221da59e4eadfcc0121dccea6b64a26d9 origin main`;
`git ls-remote` then returned `ec3f788d9dc294b808dc746506228fc09e3163af` and the GitHub API listed 3 commits,
all with the noreply email and linked to Raj2003-bubt. Old commit URLs may stay viewable on GitHub until its
caches expire (GitHub Support can purge them); copies cloned before the rewrite keep the old history.

### Readiness for M2
Core was stable: no warnings, no conflicts, sanitizer-clean, 82 regression tests. The user approved M2
(INSERT, UPDATE, DELETE; plan S4–S7) together with the final push of the rewritten history.

---

## M2 — INSERT, UPDATE, DELETE (2026-12-06) — DONE, verified

### What was added
| Path | Purpose |
|---|---|
| `src/parser.y` | `sql_stmt: select_stmt \| insert_stmt \| update_stmt \| delete_stmt`; `INSERT INTO t [(cols)] VALUES (literals)`, `UPDATE t SET col = literal {, ...} [WHERE]`, `DELETE FROM t [WHERE]`; new `%union` members and `%destructor`s for value and assignment lists; `DEFAULT`, `TRUE`, `FALSE` added to the "not supported" hint words |
| `src/ast.[ch]` | `ValueList`, `Assignment`, `StmtKind` INSERT/UPDATE/DELETE; `stmt_insert/update/delete` constructors; `--ast` trees for the new statements (values, `ASSIGN col`, locations) |
| `src/semantic.[ch]` | S4 value fits its column (INTEGER <- integer; DECIMAL <- integer or decimal; TEXT <- 'string'), S5 INSERT value count = target column count (hint lists the columns in order), S6 target column named twice (INSERT list, SET), S2 for INSERT columns and SET targets, S7 warning for UPDATE/DELETE without WHERE; reports with values, omitted columns and "every row is affected" |
| `src/main.c` | version `0.3.0-m2` |
| `tests/valid` `tests/invalid` | +10 valid, +34 invalid M2 cases (17 semantic, 15 syntax, 2 lexical); expectations computed by hand from the SQL text |
| `tests/run_tests.sh` | +2 CLI tests: `cli/ast_insert_update_delete` (trees and locations), `cli/tokens_dml_keywords` |
| `README.md`, `docs/COMPLIANCE.md`, `docs/EXERCISES.md` | M2 syntax, checks, real example output, counts, exercise updates |

Design decisions (documented, from the plan and the existing rules):
* A SET value and an INSERT value must be a **literal**: no column copies, arithmetic, `NULL` or `DEFAULT`
  (syntax errors, with the "not supported" hint for `NULL`/`DEFAULT`). INSERT takes one row.
* An unknown table stops the analysis of that statement (no cascade of column errors), as in M1.
* A value-count mismatch is reported once; the values are then not type-checked (positions are unreliable).
* A column named twice is an error; for a repeated SET column its value is not type-checked again.
* The missing-WHERE warning is also given when the statement has other errors (test `m2_s16`).

### Verified results (observed, WSL Ubuntu 24.04; `bash scripts/verify.sh m2`)
| Check | Result |
|---|---|
| Clean build | exit 0, **0 warnings** (`-Wall -Wextra -Wpedantic -Wshadow -Wstrict-prototypes`) |
| Grammar | **0 conflicts** (`%expect 0`); 43 productions, 20 non-terminals, 78 LALR states (`build/parser.output`) |
| `make test` | **128/128 passed** — 27 valid files, 78 invalid files, 23 CLI tests (all 82 M0/M1 tests unchanged and passing) |
| `make asan` (ASan + UBSan + LSan) | **128/128 passed, no sanitizer reports** |
| README examples | M1 example still identical; new M2 example compared with real output: identical |
| Student exercises | all 3 dry-run again on a temporary copy after M2: A shows `KEYWORD LIMIT`, 128/128; B 6 shift/reduce conflicts (3 states); C 130/130; bonus breaks the 3 named tests; new C step 7 behaves as described |
Evidence: `docs/evidence/m2_build.log`, `m2_tests.log`, `m2_asan.log`.

### Problems found and fixed during M2
1. My first dry-run of exercise C used `-- at: 2:39`, but the SQL is on line 3 of that file; with the
   correct answer `3:39` it passes 130/130. The exercise text was right; the harness was wrong.
2. Exercise C's bonus (`teachers` table) now breaks three tests, not two (`m2_s15` also uses `teachers`
   as an unknown table on purpose) — text updated.

### Known limitations after M2
- Not supported (documented, rejected with an error): multi-row VALUES, `INSERT ... SELECT`, `DEFAULT`,
  `NULL`, column copies or arithmetic in SET, JOIN, ORDER BY, GROUP BY, LIMIT, DISTINCT, AS, IS NULL, LIKE,
  IN, BETWEEN, functions, sub-queries, chained comparisons, empty statements `;;`, DDL.
- No constraints in the schema (no primary keys, NOT NULL, uniqueness); INSERT does not require any column.
- Numeric literals are not range-checked (no evaluation).
- Other M1 limitations unchanged: after a lexical or syntax error the rest of that statement is skipped;
  columns count bytes; a tab counts as 1 column.

### Next: M3 — evidence (approved by the user on 2026-12-06 after the M2 push)
Test report (`TEST_REPORT.md`) from the observed runs, then M4 handover documents (grammar reference,
demo script, viva Q&A).

---

## M3 — Comprehensive testing and technical test report (2026-12-07) — DONE, verified

No compiler source file changed in M3 (`src/` is identical to M2); M3 adds tests, test tooling and documents.

### What was added
| Path | Purpose |
|---|---|
| `tests/valid`, `tests/invalid` | +4 valid, +15 invalid edge cases (4 lexical, 7 syntax, 4 semantic): comments/line breaks inside DML, `''''` and non-ASCII strings, `NOT NOT`, `!=`, warnings with exit 0, `12abc`/`"dq"`/`- 5` in DML, keyword as table name, empty `()`, missing `;` at end of input, three-statement recovery, keyword-prefixed identifiers, unknown column + value count, mixed results counted |
| `tests/run_tests.sh` | +8 CLI tests: `--help`/`-h`, `--tokens --ast` together, no AST after a syntax error, NUL byte, directory as input, whitespace-only input, CRLF in DML, 2100 DML statements |
| `scripts/qa.sh` (`make qa`) | each sanitizer alone + canaries; robustness (27,156 generated inputs); gcov coverage with per-file cross-check; stages can be run alone |
| `scripts/runner_selfcheck.sh` | proves the test runner reports planted wrong expectations |
| `scripts/test_matrix.sh` | generates `docs/TEST_MATRIX.md` (all 155 tests) from a fresh run |
| `docs/TEST_REPORT.md`, `docs/TEST_MATRIX.md` | technical test report and per-test matrix |
| `Makefile`, `.gitignore` | `qa` target; `build-qa-*`, `*.gcda/*.gcno/*.gcov` ignored and cleaned |

### Verified results (observed, WSL Ubuntu 24.04)
| Check | Result | Evidence |
|---|---|---|
| `bash scripts/verify.sh m3` | build exit 0, **0 warnings, 0 conflicts**; `make test` **155/155**; `make asan` **155/155**, no sanitizer reports | `m3_build.log`, `m3_tests.log`, `m3_asan.log` |
| `scripts/qa.sh m3` — sanitizers alone | 3 canaries detected; ASan 155/155, UBSan 155/155, LSan 155/155; 0 reports | `m3_sanitizers.log` |
| `scripts/qa.sh m3` — robustness | 27,156 runs, 0 failures; exit 4 = 16,564 (16,539 are prefixes holding only header comments — disclosed in the report), 2 = 8,315, 1 = 1,628, 3 = 414, 0 = 235 | `m3_robustness.log` |
| `scripts/qa.sh m3 coverage` | lines: ast.c 95.83 %, diag.c 90.38 %, lexer.l 89.44 %, main.c 95.00 %, parser.y 100 %, schema.c 97.33 %, semantic.c 98.55 %; 7 of 7 cross-checked | `m3_coverage.log` |
| `scripts/runner_selfcheck.sh m3` | exactly the 4 planted mistakes reported (151/155 on the planted copy) | `m3_runner_selfcheck.log` |
| `scripts/test_matrix.sh m3` | 155 tests in the matrix, 155 PASS, same as the runner | `docs/TEST_MATRIX.md` |
Full QA run (all three stages): 15 min 26 s.

### Problems found and fixed during M3
1. **Coverage summary defect (test tooling).** The first `qa.sh` run reported `semantic.c: 82.48 % of 1849`
   lines — gcov's grand total, wrongly attached to the last file by the summary parser. Fixed: each
   `File '…'` record is read separately, the grand total is printed on its own line, and every file's
   line figure is cross-checked by recounting the annotated `.gcov` output (a file that cannot be
   cross-checked is reported as UNAVAILABLE and fails the stage). The first corrected run did exactly
   that — 0 of 7 verified, because gcov was run from the build directory and could not find the
   sources — and was fixed by running gcov from the project root. Original logs of the first run:
   `docs/evidence/archive/m3_qa_run1_2026-12-07_0013/` (unchanged; its sanitizer and robustness logs
   are byte-identical to `m3_sanitizers.log` / `m3_robustness.log`).
2. One hand-computed expectation (`m3_x04`, end of input at 8:1, not 7:1) was recounted from the file
   before the first run. All 27 new tests passed on their first run; no compiler bug was found.
3. A claim in the first draft of the test report ("41 syntax tests with `-- at:`") was checked against
   the files and corrected to 31 before publishing.

### Known limitations after M3
- Compiler limitations unchanged (see M2 above and README "Not supported").
- Testing: one platform (WSL 2, GCC 13); no valgrind / static analyser / coverage-guided fuzzer (none
  installed); robustness checks crash-freedom and exit codes, not message correctness; out-of-memory
  paths untested (no fault injection). Details: `docs/TEST_REPORT.md` §12, §15.

### Next (needs the user's approval): M4 — handover
Grammar/token reference (`GRAMMAR.md`), 3–5 minute demo script, viva Q&A, final guideline audit.

## M4 — Final lab demonstration and viva preparation (2026-12-07) — DONE, verified

One compiler source file changed (`src/main.c`: a reporting defect, below, and version `0.4.0-m4`).
Everything else in M4 is documentation, demonstration material and checking scripts.

### What was added
| Path | Purpose |
|---|---|
| `docs/ARCHITECTURE.md` | 10-step pipeline, diagrams, modules, functions and data structures, Flex/Bison integration, how errors travel |
| `docs/LEXER_GUIDE.md`, `docs/PARSER_GUIDE.md`, `docs/SEMANTIC_ANALYSIS_GUIDE.md` | phase guides built from the real `lexer.l`, `parser.y`, `semantic.c`, with real `--tokens` / `--ast` / diagnostic output |
| `docs/DEMO_GUIDE.md`, `docs/DEMO_SCRIPT.md` | 27 demo cases with command, real output, exit code and module; 3-minute, 8–10-minute and full technical demos; troubleshooting |
| `examples/demo_valid.sql`, `examples/demo_invalid.sql`, `examples/expected/` | demo inputs and the 27 recorded outputs |
| `docs/TEAM_ROLES.md` | three-member plan with placeholders (Member 1–3), blank contribution record |
| `docs/VIVA_QUESTIONS.md` | 60 questions (20 basic, 25 intermediate, 15 advanced) + 15 follow-ups |
| `docs/PRACTICE_EXERCISES.md` | 12 exercises (11 executable, 1 conceptual) with separate answers |
| `scripts/demo_check.sh` | re-runs every demo case and compares output and exit code |
| `scripts/doc_check.sh` | re-runs every `$` example in the M4 guides and checks relative links |
| `tests/invalid/m4_x01_*`, `tests/invalid/m4_l01_*` | regression tests for the M4 fix |

### Defect found and fixed
An erroneous last statement without a closing `;` was not counted in the summary
(`echo "SELECT * FROM students" | ./queryguard` → "0 statements (0 valid, 0 invalid), 1 error"). Exit code
and message were already correct. `main()` now counts one more invalid statement when `yyparse()` gives up.
The two new tests failed on the old binary (155/157) and pass after the fix (157/157).

### Verified results (observed, WSL Ubuntu 24.04)
| Check | Result | Evidence |
|---|---|---|
| `bash scripts/verify.sh m4` | build exit 0, **0 warnings, 0 conflicts**; `make test` **157/157**; `make asan` **157/157**, no sanitizer reports | `m4_build.log`, `m4_tests.log`, `m4_asan.log` |
| `bash scripts/qa.sh m4 all` | sanitizers alone: 3 canaries detected, ASan/UBSan/LSan 157/157 each, 0 reports; robustness 27,564 runs, 0 failures (exit 4 = 16,882, 2 = 8,392, 1 = 1,639, 3 = 414, 0 = 237); coverage 7 of 7 verified, line figures unchanged from M3 | `m4_sanitizers.log`, `m4_robustness.log`, `m4_coverage.log` |
| `bash scripts/demo_check.sh m4` | **27/27** demo cases match recorded output and exit code | `m4_demo.log` |
| `bash scripts/doc_check.sh m4` | 52 examples matched, 36 links, 0 broken | `m4_docs.log` |
| `bash scripts/test_matrix.sh m4` | 157 tests, 157 PASS | `docs/TEST_MATRIX.md` |
| `bash scripts/runner_selfcheck.sh m4` | exactly the 4 planted mistakes reported | `m4_runner_selfcheck.log` |

### Known limitations after M4
- Compiler limitations unchanged (README "Not supported": no JOIN, ORDER BY, NULL, subqueries, …).
- Testing limitations unchanged (`TEST_REPORT.md` §12, §15): one platform, no valgrind or fuzzer.
- Member names and individual contributions are not recorded by Claude; the group fills in
  `TEAM_ROLES.md` §6 and confirms the instructor's AI-assistance policy and topic uniqueness.

### Next
None. M4 is the last planned milestone; no further milestone or GUI is planned.
