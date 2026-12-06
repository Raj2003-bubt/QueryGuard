# QueryGuard — Technical Test Report (Milestone M3)

Project: **QueryGuard — Mini SQL Compiler with Syntax Validation and Semantic Error Detection**
(Flex + Bison + GNU C, Compiler Design Lab). Report date: 2026-12-07.
Software under test: `queryguard` built from `src/` at M2 functionality (`--version` prints `QueryGuard 0.3.0-m2`;
M3 changed no compiler source code — it added tests, test tooling and documentation).

Every number in this report was produced by a run on the machine described in §3 and is stored in an
evidence log under `docs/evidence/`. Nothing is estimated. The per-test table is `docs/TEST_MATRIX.md`.

---

## M4 addendum (2026-12-07) — re-run after the M4 fix

Sections 1–15 below are the M3 report and keep their M3 figures. In M4 one reporting defect in
`src/main.c` was fixed (see below), 2 regression tests were added, and the whole QA was run again on
`QueryGuard 0.4.0-m4` on the same machine (§3). Results, all observed:

| Area | M4 result | Evidence |
|---|---|---|
| Clean build | exit 0, **0 compiler warnings**, **0 grammar conflicts** | `m4_build.log` |
| Regression tests | **157/157 passed** — 126 SQL test files (31 valid, 95 invalid) + 31 command-line tests | `m4_tests.log`, `TEST_MATRIX.md` (regenerated) |
| ASan + UBSan + LSan together (`make asan`) | **157/157, 0 sanitizer reports** | `m4_asan.log` |
| Each sanitizer alone | ASan 157/157, UBSan 157/157, LSan 157/157, 0 reports; 3 canaries detected | `m4_sanitizers.log` |
| Robustness (same generators and seeds as §12) | **27,564 runs, 0 failures**; set A now covers 126 files, 25,638 bytes. Exit codes: 4 = 16,882; 2 = 8,392; 1 = 1,639; 3 = 414; 0 = 237. As in §12, exit 4 means the input held no SQL statement (in set A, prefixes cut inside the header comments), so those runs show only crash-freedom | `m4_robustness.log` |
| Line coverage (gcov) | unchanged from §13: ast.c 95.83 %, diag.c 90.38 %, lexer.l 89.44 %, main.c 95.00 %, parser.y 100 %, schema.c 97.33 %, semantic.c 98.55 %; 7 of 7 cross-checked. Branches: main.c 93.94 % of 66 (M3: 95.45 %), all other files as in §13 | `m4_coverage.log` |
| Test-runner self-check | exactly the 4 planted mistakes reported (153/157 on the planted copy) | `m4_runner_selfcheck.log` |
| Demonstration commands | 27/27 demo cases give their recorded output and exit code | `m4_demo.log`, `docs/DEMO_GUIDE.md` |
| Documentation examples | 52 `$` examples in the M4 guides re-run and matched; 36 relative links, 0 broken | `m4_docs.log` |

**Defect fixed in M4 (`src/main.c`).** When the last statement of the input had an error and no `;`
followed it, Bison's error recovery reached the end of the input without reducing a statement, so the
summary did not count it: `echo "SELECT * FROM students" | ./queryguard` printed
"0 statements (0 valid, 0 invalid), 1 error". The exit code and the error message were already correct;
only the count was wrong. `main()` now adds one invalid statement when `yyparse()` gives up, and the same
input prints "1 statement (0 valid, 1 invalid)". Regression tests `invalid/m4_x01` (syntax) and
`invalid/m4_l01` (lexical) failed on the old binary (155/157) and pass after the fix (157/157).

---

## 1. Executive summary

| Area | Result | Evidence |
|---|---|---|
| Clean build | exit 0, **0 compiler warnings** (`-Wall -Wextra -Wpedantic -Wshadow -Wstrict-prototypes`) | `m3_build.log` |
| Grammar | **0 conflicts** (`%expect 0`); 43 productions, 20 non-terminals, 78 LALR(1) states | `m3_build.log`, `build/parser.output` |
| Regression tests | **155/155 passed** — 124 SQL test files + 31 command-line tests | `m3_tests.log`, `TEST_MATRIX.md` |
| ASan + UBSan + LSan together (`make asan`) | **155/155 passed, 0 sanitizer reports** | `m3_asan.log` |
| Each sanitizer alone (3 separate builds) | ASan 155/155, UBSan 155/155, LSan 155/155; **0 reports**; each sanitizer proved active by a deliberately broken canary program | `m3_sanitizers.log` |
| Robustness (truncated files, random token soups, random bytes) | **27,156 runs, 0 failures** (no crash, hang, sanitizer report or exit code outside 0–4). 16,564 of these runs ended with exit 4 because the input held no SQL statement — see §12 | `m3_robustness.log` |
| Line coverage of the 7 source files (gcov) | 89.44 % – 100 % per file; every figure cross-checked by a recount | `m3_coverage.log` |
| Test-runner self-check | 4 deliberately wrong expectations planted in a copy → exactly those 4 reported as FAIL | `m3_runner_selfcheck.log` |

No test failed during M3, so no compiler source code had to be fixed. One defect was found and fixed in the
new **test tooling** (the coverage summary, §13).

---

## 2. Testing methodology

1. **Black-box regression tests.** Each SQL test is a file in `tests/valid/` or `tests/invalid/` whose
   header states the expected outcome:
   `-- expect: <exit code> [CATEGORY]`, optionally `-- errors: N`, `-- warnings: N`,
   `-- at: line:col` (location of the first error) and any number of `-- contains: text`.
   `tests/run_tests.sh` runs the real binary on each file and checks **every** stated expectation;
   for exit code 0 it also checks that no error line is printed. It also runs 31 command-line tests
   (options, standard input, input limits, unusual input).
2. **Expectations are written by hand from the SQL text**, never copied from program output: line and column
   numbers are counted from the file (header lines included), message texts come from the design. When a
   hand count was wrong, the count was redone from the text (§13), not adjusted to the output.
3. **The runner is itself tested** (`scripts/runner_selfcheck.sh`): one wrong exit code, one wrong column,
   one wrong error count and one wrong message are planted in a temporary copy; the runner must report
   exactly those four.
4. **Memory safety** is checked dynamically with GCC's sanitizers: the whole suite under ASan+UBSan+LSan
   (`make asan`), then each sanitizer alone in its own build (`scripts/qa.sh`). A finding makes the program
   exit with 99, which no test expects, so it fails the test.
5. **Robustness**: inputs that no human wrote (every prefix of every test file, pseudo-random token sequences,
   random bytes) under the sanitizers — the program must never crash, hang or leave the 0–4 exit codes.
6. **Coverage** is measured, not estimated: gcov on a `--coverage` build while the full suite runs.
7. **Fresh evidence**: all results below come from runs made for this report (2026-12-06/07), not from
   earlier milestone logs. The M0–M2 evidence logs are kept unchanged for history.

### Reproduce everything (WSL Ubuntu or Linux, from the project folder)
```bash
bash scripts/verify.sh m3            # clean build, warnings, conflicts, make test, make asan  (~3 min)
bash scripts/qa.sh m3                # each sanitizer alone, robustness, gcov coverage          (~15 min)
bash scripts/qa.sh m3 coverage       # only the coverage stage                                  (~1 min)
bash scripts/runner_selfcheck.sh m3  # the test runner catches planted mistakes
make && bash scripts/test_matrix.sh m3   # regenerate docs/TEST_MATRIX.md from a fresh run
```
From Windows PowerShell prefix each command with
`wsl -d Ubuntu --cd /mnt/c/Users/hp/Desktop/QueryGuard/QueryGuard_Claude_Setup --`.

---

## 3. Testing environment

| Item | Version / value (observed) |
|---|---|
| Host OS | Windows 11 Pro 10.0.22000 |
| Test OS | WSL 2, Ubuntu 24.04.4 LTS, kernel 6.18.58.1-microsoft-standard-WSL2, x86_64, 12 CPUs |
| Scanner generator | flex 2.6.4 |
| Parser generator | GNU Bison 3.8.2 |
| C compiler | gcc (Ubuntu 13.3.0-6ubuntu2~24.04.1) 13.3.0 — real GNU GCC |
| Build tool | GNU Make 4.3 |
| Coverage | gcov 13.3.0 (part of GCC) |
| Sanitizer runtimes | libasan.so.8, libubsan.so.1, liblsan.so.0 (GCC 13) |
| Scripting | bash 5.2.21, GNU Awk 5.2.1, GNU coreutils `timeout` 9.4 |
| Not available / not used | valgrind, lcov, gcovr, cppcheck, clang (not installed; nothing was installed for M3) |

---

## 4. Test inventory

| Group | Files / tests | M0 | M1 | M2 | M3 (new) |
|---|---|---|---|---|---|
| Valid SQL (exit 0) | 31 | 3 | 14 | 10 | 4 |
| Lexical errors (exit 1) | 14 | 4 | 4 | 2 | 4 |
| Syntax errors (exit 2) | 46 | 4 | 20 | 15 | 7 |
| Semantic errors (exit 3) | 33 | — | 12 | 17 | 4 |
| Command-line tests | 31 | 21 (M0+M1) | | 2 | 8 |
| **Total** | **155** | | | | 19 files + 8 CLI |

(`m1_s13` is counted as a syntax test: it shows that a syntax error is reported before semantic analysis.)
Assertions in the SQL files: 65 exact first-error locations (`-- at:`), 71 exact error counts, 21 exact
warning counts, 172 required output texts (`-- contains:`), plus the exit code and category of every file.

---

## 5. Lexer testing (`src/lexer.l`)

Seven token categories are produced: KEYWORD, IDENTIFIER, INTEGER, DECIMAL, STRING, OPERATOR, DELIMITER.

| What is tested | Tests (see matrix) | Result |
|---|---|---|
| Token table with category, line:column and lexeme (`--tokens`) | `cli/tokens_table`, `cli/tokens_dml_keywords`, `cli/tokens_and_ast_together` | PASS |
| Keywords in any letter case | `m0_02`, `m1_07`, `m2_10`, `cli/tokens_dml_keywords` | PASS |
| Longest match: `fromage`, `setting` are identifiers, not `FROM`/`SET` + text | `m3_s01` | PASS |
| Signed and decimal numbers; `'-5'` vs `'- 5'` | `m1_06`, `m2_03`, `m3_l03` | PASS |
| Strings: `''` escape, `''''`, empty `''`, `;` and `--` inside strings, non-ASCII inside strings | `m1_13`, `m2_03`, `m3_02` | PASS |
| Comments and line breaks between any tokens; CRLF line endings | `m0_03`, `m3_01`, `cli/crlf_line_endings`, `cli/dml_crlf_line_endings` | PASS |
| Lexical errors: invalid character, NUL byte, non-ASCII outside strings, unterminated string, malformed number (`12abc`), `1.`, double-quoted text | `m0_01..03`, `m0_08`, `m1_l01..l04`, `m2_l01..l02`, `m3_l01..l04`, `cli/nul_byte_in_input` | PASS |
| Limits: identifier 63 chars accepted / 64 rejected; string 255 accepted / 256 rejected | `cli/ident_63…`, `cli/ident_64…`, `cli/string_255…`, `cli/string_256…` | PASS |
| A lexical error is reported once even with `--tokens` (two scans) | `cli/tokens_error_reported_once` | PASS |
| Unterminated string gives back a swallowed `;` so the next statement is still checked | `m1_l04`, `m2_l02` | PASS |

---

## 6. Parser testing (`src/parser.y`)

| What is tested | Tests | Result |
|---|---|---|
| All four statements: SELECT, INSERT (with/without column list), UPDATE (one or more `SET`), DELETE, each with/without WHERE | `valid/m1_*`, `valid/m2_*`, `valid/m3_*` | PASS |
| WHERE: `AND`, `OR`, `NOT`, `NOT NOT`, parentheses, all 7 comparison operators incl. `!=` | `m1_02`, `m1_05`, `m2_09`, `m3_03` | PASS |
| Exact "unexpected X, expecting Y" messages (LAC) with line:column | 46 syntax files, 31 of them with an exact `-- at:` | PASS |
| Missing keywords/tokens (`INTO`, `VALUES`, `SET`, `FROM`, `(`, `)`, `;` at end of input) | `m2_x01..x03`, `m2_x07`, `m2_x10`, `m2_x14`, `m3_x04`, `m3_x06` | PASS |
| Constructs outside the subset rejected honestly (`NULL`, `ORDER BY`, `JOIN`, multi-row VALUES, `SET a = b`) with a "not part of QueryGuard's SQL subset" hint where applicable | `m1_x09`, `m1_x10`, `m2_x05`, `m2_x06`, `m2_x09` | PASS |
| Keyword used as a name, empty lists `()`, trailing commas, `WHERE;` | `m1_x14`, `m3_x01`, `m2_x03`, `m3_x03`, `m2_x12`, `m3_x07` | PASS |
| Very deep nesting (300 parentheses) and very long scripts (2000 SELECT, 2100 DML statements) | `cli/deep_nesting_300`, `cli/many_statements_2000`, `cli/many_dml_statements_2100` | PASS |

## 7. AST testing (`src/ast.c`)

| What is tested | Tests | Result |
|---|---|---|
| Precedence visible in the tree: `a OR b AND NOT c` = `OR(a, AND(b, NOT c))` | `cli/ast_tree_precedence` | PASS |
| INSERT/UPDATE/DELETE trees: columns, values, `ASSIGN col`, where; exact source locations (e.g. `values (1:33)`, `ASSIGN cgpa (2:21)`) | `cli/ast_insert_update_delete` | PASS |
| No tree is built for a statement with a syntax error | `cli/ast_not_built_on_syntax_error` | PASS |
| Normalised condition text in the report (fully parenthesised) | `m1_05`, `m2_09`, `m3_03` | PASS |
| Every AST node freed (also nodes discarded during error recovery, via Bison `%destructor`) | all tests under LeakSanitizer (§11) | 0 leaks |

## 8. Semantic analysis testing (`src/semantic.c`, `src/schema.c`)

| Rule | Tests | Result |
|---|---|---|
| S1 unknown table (+ "did you mean"), no cascade of column errors | `m1_s01`, `m1_s02`, `m2_s01`, `m2_s12`, `m2_s15` | PASS |
| S2 unknown column in SELECT list, INSERT column list, SET target, WHERE (+ suggestions) | `m1_s03`, `m1_s04`, `m2_s02`, `m2_s08`, `m2_s13`, `m3_s01`, `m3_s02` | PASS |
| S3 comparison types (column vs literal, column vs column, literal vs literal) | `m1_s05..s08`, `m1_s10`, `m2_s11`, `m3_s03` | PASS |
| S4 stored value fits column (INTEGER ← integer; DECIMAL ← integer/decimal; TEXT ← string) | `m2_s06`, `m2_s07`, `m2_s09`, `m2_s16`, `m2_03` | PASS |
| S5 INSERT value count = target column count (with and without column list) | `m2_s03`, `m2_s04`, `m3_s02` | PASS |
| S6 target column named twice (INSERT list, SET list; case-insensitive) | `m2_s05`, `m2_s10`, `m3_s04` | PASS |
| Several independent errors in one statement are all reported | `m1_s09`, `m2_s14` | PASS |
| Warnings W1 (column selected twice), W2 (constant condition), S7 (UPDATE/DELETE without WHERE) keep exit 0 | `m1_09`, `m1_10`, `m2_05`, `m2_07`, `m3_04` | PASS |

## 9. SQL statement validation (end-to-end)

* Valid statements get a report: table, typed columns or values (`id INTEGER <- 1, …`), omitted columns,
  normalised condition, number of comparisons checked, and "every row is affected" for UPDATE/DELETE
  without WHERE (`valid/*`, 31 files, all with exit 0).
* Mixed scripts: valid, invalid and warning statements in one input are each reported and counted in the
  summary line, e.g. `Summary: 4 statements (2 valid, 2 invalid), 2 errors, 1 warning -> INVALID`
  (`m3_s04`, `m2_08`, `m1_s12`, `m2_s17`).

## 10. Command-line testing and error handling

| Behaviour | Tests | Result |
|---|---|---|
| Exit codes 0 valid / 1 lexical / 2 syntax / 3 semantic / 4 usage; the **first** error decides | every test; `m1_s12`, `m1_s13`, `m2_s17` | PASS |
| Input from a file, from standard input, `-` = standard input | `cli/stdin_valid`, `cli/stdin_dash`, all file tests | PASS |
| `--tokens`, `--ast`, `--schema`, `--version`, `--help`/`-h`, options combined | `cli/*` (15 tests) | PASS |
| Usage errors (exit 4): unknown option, two files, missing file, directory, empty / comment-only / whitespace-only input, input over 1 MiB | `cli/*` | PASS |
| Input of exactly 1 MiB accepted, 1 MiB + 1 byte rejected | `cli/input_exactly_1MiB`, `cli/input_over_1MiB` | PASS |
| **Error recovery**: after a lexical or syntax error the parser skips to the next `;` and checks the remaining statements; the summary counts all of them | `m0_07`, `m1_l02`, `m1_x17`, `m2_x13`, `m3_l04` (3 lexical errors in 3 statements), `m3_x05` (3 different statement types), `m3_x04` | PASS |

---

## 11. Memory safety — ASan, UBSan, LSan

**Combined run** (`make asan`, flags `-fsanitize=address,undefined`, leak detection on, findings exit 99):
**155/155 passed, sanitizer reports: none** (`docs/evidence/m3_asan.log`).

**Each sanitizer alone** (`scripts/qa.sh`, `docs/evidence/m3_sanitizers.log`):

| Sanitizer | Canary (deliberate bug, same flags) | Full suite | Reports |
|---|---|---|---|
| AddressSanitizer (+ leak check at exit) | heap overflow → `heap-buffer-overflow`, exit 99 | 155/155 | 0 |
| UndefinedBehaviorSanitizer (`-fno-sanitize-recover=all`) | `INT_MAX + 1` → `signed integer overflow`, exit 99 | 155/155 | 0 |
| LeakSanitizer (standalone) | lost `malloc` → `detected memory leaks`, exit 99 | 155/155 | 0 |

The canaries prove that each sanitizer really detects errors in this environment, so "0 reports" is a
meaningful result. `ldd` confirmed each test binary was linked to its sanitizer runtime.

## 12. Robustness testing

Binary built with ASan + UBSan + LSan; each run limited to 5 s; pass = exit code 0–4, no sanitizer
report, no hang (`docs/evidence/m3_robustness.log`).

| Input set | Runs |
|---|---|
| A. every test file cut off after every byte (124 files, 25,232 bytes → prefixes of length 0…size) | 25,356 |
| B. pseudo-random token sequences (keywords, names, literals, operators, `'open` strings, `"dq"`, `@`, `--`; fixed seed 2026) | 1,500 |
| C. random bytes 0–255, 1–400 bytes each (fixed seed 7) | 300 |
| **Total** | **27,156 — 0 failures** |

Exit codes observed: 4 = 16,564; 2 = 8,315; 1 = 1,628; 3 = 414; 0 = 235.

**Disclosure — what these runs do and do not show.** 16,564 runs (61 %) ended with exit 4, *"no SQL
statements"*. Counting from the test files themselves: every test file starts with header comment lines,
and 16,539 of the 25,356 prefixes in set A consist only of those comments and whitespace (another 496
end in a lone `-`, the first character of a `--`, and correctly give a lexical error). The remaining 25
exit-4 runs come from sets B and C. Those header-only runs exercise only comment skipping and the
empty-input path, **not** the parser or the semantic analyser. The deeper part of this test is the
10,592 runs that ended with exit 0–3. These runs check only that the program **never crashes, hangs,
corrupts memory or leaks** on unexpected input; they do not check that the messages are correct (that
is what the 155 regression tests do). The random inputs are simple fixed-seed generators, not a
coverage-guided fuzzer.

## 13. Coverage (gcov)

Build with `--coverage -O0`, full suite run once (155/155 passed), then gcov 13.3.0
(`docs/evidence/m3_coverage.log`). Each file's figures are taken from its own gcov record, and every line
figure was recounted independently from gcov's annotated `.gcov` output — all 7 matched ("verified").

| Source file | Lines executed | Branches taken at least once |
|---|---|---|
| `src/ast.c` | 95.83 % of 288 | 81.61 % of 87 |
| `src/diag.c` | 90.38 % of 52 | 70.00 % of 20 |
| `src/lexer.l` (C code in rule actions and helpers) | 89.44 % of 161 | 72.06 % of 68 |
| `src/main.c` | 95.00 % of 100 | 95.45 % of 66 |
| `src/parser.y` (C code in rule actions and helpers) | 100.00 % of 64 | 91.67 % of 12 |
| `src/schema.c` | 97.33 % of 75 | 90.00 % of 60 |
| `src/semantic.c` | 98.55 % of 275 | 95.14 % of 185 |

Code generated by Flex/Bison (informational): `lex.yy.c` 49.45 % of 362 lines, `parser.tab.c` 79.66 % of
472 lines — much of it is generator support code that this program never needs. gcov's grand total over
all files including generated code: 82.48 % of 1,849 lines.

Lines never executed by the suite are mainly defensive code: out-of-memory handlers (`ast.c`, `lexer.l`,
`main.c`), `default:`/`"?"` fallbacks of name functions, token names that the `--tokens` tests never print
(`AND`, `OR`, `NOT`, `<=`, `>=`, `<>`, `<`, `>`, `*`, DECIMAL), and in `semantic.c` only two defensive
fallbacks that a parsed statement cannot reach (a bare operand as a whole condition, lines 178–182, and the
final `return 0` of `value_fits`, line 200). Line coverage shows which code ran, not that every behaviour of it was checked.

**Defect found and fixed (test tooling, not compiler code).** The first QA run (2026-12-07 00:13) printed
`src/semantic.c  Lines executed: 82.48 % of 1849`. That figure was wrong: the summary parser in
`scripts/qa.sh` let gcov's unlabeled grand-total line overwrite the record of the last file listed.
The parser now reads each `File '…'` record separately, reports the grand total on its own line, and
cross-checks every file by a recount (a first corrected version could not find the sources for the
recount and therefore reported all 7 files as *unavailable* instead of passing them — fixed by running
gcov from the project root). The original run's logs are kept unchanged in
`docs/evidence/archive/m3_qa_run1_2026-12-07_0013/`; its sanitizer and robustness results are the ones
reported in §11–§12 (identical SHA-256), its coverage log is superseded by `m3_coverage.log`.

---

## 14. Regression testing

* All 82 M0/M1 tests and all 46 M2 tests still pass unchanged; M3 added 27 (19 SQL files, 8 command-line).
* The runner self-check (`m3_runner_selfcheck.log`) reported exactly the 4 planted mistakes:
  `exit=0/3`, `at=6:13/6:14`, `errors=2/3`, `[missing: unexpected identifier, expecting FROM]`.
* One hand-computed expectation of a new M3 test was wrong before the first run (`m3_x04`: end of input is
  at line 8, column 1, not line 7, because the file ends with a newline); it was recounted from the file
  before running. All 27 new tests passed on their first run.
* Every milestone keeps its evidence: `docs/evidence/m0_*`, `m1_*`, `m2_*`, `m3_*`.

## 15. Limitations and known issues

Of the compiler (documented in `README.md`):
* SQL subset only: no JOIN, ORDER BY, GROUP BY, LIMIT, DISTINCT, aliases, NULL, LIKE/IN/BETWEEN,
  functions, arithmetic, sub-queries, multi-row VALUES, DDL — all rejected with an error, never accepted.
* No constraints in the schema (keys, NOT NULL, uniqueness); numbers are not range-checked.
* After a lexical or syntax error the rest of that statement is skipped, so a second mistake in the same
  statement is not reported (later statements are).
* Columns count bytes, so a multi-byte UTF-8 character shifts later column numbers; a tab counts as 1.

Of the testing:
* Tested on one platform only (WSL 2 Ubuntu 24.04, GCC 13); not on native Linux distributions, macOS or Windows.
* No valgrind, static analyser or coverage-guided fuzzer was used (not installed; none were installed).
* Robustness runs check crash-freedom and exit-code range only; 61 % of them were header-only inputs (§12).
* Coverage is line/branch coverage of the hand-written code; out-of-memory paths are not tested (no fault injection).
* `--tokens` output is checked for a subset of token kinds (§13).

## 16. Conclusion

QueryGuard's lexer, parser, AST and semantic analyser pass all 155 regression tests from a clean build with
no compiler warnings and no grammar conflicts. The full suite is clean under AddressSanitizer,
UndefinedBehaviorSanitizer and LeakSanitizer, together and separately, and 27,156 generated inputs caused no
crash, hang, memory error or leak. Measured line coverage of the hand-written source files is 89 %–100 %.
The tests cover every requirement of the course guideline that software can check (≥ 5 token categories,
≥ 5 productions, ≥ 3 features, ≥ 5 valid and ≥ 5 invalid demonstrations; see `docs/COMPLIANCE.md`).
The limits of this evidence are stated in §12 and §15.
