# QueryGuard — Guideline Compliance Audit

Source of requirements: `docs/PROJECT GUIDELINES.pdf` (both pages). Status as of **Milestone M4, 2026-12-07**.
Every "Met" row points at evidence that was actually produced. Evidence logs: `docs/evidence/m4_*.log`
(regenerate with `bash scripts/verify.sh m4`, `bash scripts/qa.sh m4`, `bash scripts/demo_check.sh m4` and
`bash scripts/doc_check.sh m4` in WSL/Linux; M0–M3 logs are kept for history). Full test evidence:
`docs/TEST_REPORT.md`; every test with expected and actual result: `docs/TEST_MATRIX.md`. Demonstration
and viva material: `docs/DEMO_GUIDE.md`, `docs/DEMO_SCRIPT.md`, `docs/TEAM_ROLES.md`, `docs/VIVA_QUESTIONS.md`.

## Mandatory requirements (PDF §2)

| # | Requirement | Status | Evidence |
|---|---|---|---|
| R1 | Exactly three students per group, distinct topic | **Group must confirm** | Not verifiable by software. "Mini SQL Query Validator" is a *suggested* topic in the PDF, so another group may choose it — confirm with the instructor. |
| R2 | At least one Flex `.l` file | Met | `src/lexer.l` |
| R2 | At least one Bison `.y` file | Met | `src/parser.y` |
| R2 | C code for semantic actions / processing | Met | `src/semantic.c`, `src/schema.c`, `src/ast.c`, `src/diag.c`, `src/main.c`; Bison actions build the AST |
| R3 | ≥ 5 meaningful token categories | Met — **7** | KEYWORD, IDENTIFIER, INTEGER, DECIMAL, STRING, OPERATOR, DELIMITER (`lexer.l` header; `--tokens` output; test `cli/tokens_table`) |
| R3 | ≥ 5 meaningful grammar productions | Met — **43** productions, 20 non-terminals, 78 LALR states | `src/parser.y`; Bison report `build/parser.output` (rules 1–43) |
| R4 | ≥ 3 functional features beyond printing tokens | Met — **9 beyond the token table** (F2–F10; 10 features with F1) | see feature table below |
| R5 | Useful results for valid input | Met | per-statement report: table, typed columns, fully-parenthesised condition, comparisons checked; for INSERT/UPDATE each value with its column type, omitted columns, "every row is affected" (tests `valid/m1_*`, `valid/m2_*`, `valid/m3_*` with `-- contains:` assertions) |
| R5 | Informative messages for invalid input | Met | `error[CATEGORY] line L, col C: message` + hints; exact locations asserted by `-- at:` in 67 tests |
| R6 | Demonstrate ≥ 5 valid and ≥ 5 invalid cases | Met — **31 valid, 95 invalid** test files (15 lexical, 47 syntax, 33 semantic), plus 31 command-line tests; demo set: 7 valid + 11 invalid/warning cases | `docs/evidence/m4_tests.log`: 157/157 passed; per-test table `docs/TEST_MATRIX.md`; demo: `docs/DEMO_GUIDE.md`, `docs/evidence/m4_demo.log` |
| R7 | Build and run with Flex, Bison and GCC | Met | `docs/evidence/m4_build.log`: flex 2.6.4, GNU Bison 3.8.2, GNU gcc 13.3.0, GNU Make 4.3 in WSL Ubuntu 24.04; 0 warnings, 0 conflicts |

## Important instructions (PDF §4)

| Instruction | Status | Evidence / action |
|---|---|---|
| Not a token-recognition-only program | Met | lexical → syntax (AST) → semantic pipeline; semantic tests `invalid/m1_s*`, `invalid/m2_s*`, `invalid/m3_s*` |
| All three members participate in design, coding, testing, demonstration | **Group responsibility** | `docs/TEAM_ROLES.md` proposes a division of the demonstration and preparation, with a blank contribution record; `docs/EXERCISES.md` and `docs/PRACTICE_EXERCISES.md` give hands-on tasks. Contributions must be recorded truthfully by the group — Claude does not record or invent them. |
| No copied implementations / misrepresented contributions | **Group responsibility** | Code written for this project in this repository (git history). Confirm the instructor's AI-assistance policy and disclose AI assistance as required (`TEAM_ROLES.md` §6). |
| Every member can explain tokens, grammar, integration, functionality | **Group responsibility** (material provided) | `docs/ARCHITECTURE.md`, `LEXER_GUIDE.md`, `PARSER_GUIDE.md`, `SEMANTIC_ANALYSIS_GUIDE.md`; 60 viva questions + 15 follow-ups (`VIVA_QUESTIONS.md`); integration drill (`TEAM_ROLES.md` §5) |

## Functional features (R4)

| # | Feature | Where | Tests |
|---|---|---|---|
| F1 | Token table with category, position and lexeme (`--tokens`) | `lexer.l: lexer_print_tokens` | `cli/tokens_table`, `cli/tokens_error_reported_once` |
| F2 | Syntax validation with exact "expecting ..." messages (LAC) and line/column | `parser.y` | `invalid/m1_x*`, `invalid/m2_x*`, `invalid/m3_x*`, `invalid/m0_04..07` |
| F3 | Error recovery: continues after a bad statement, reports all of them | `parser.y: error ';'`, `lexer.l` yyless; `main.c` counts an unfinished last statement | `m0_07`, `m1_l02`, `m1_l04`, `m1_s12`, `m1_x17`, `m2_x13`, `m2_l01`, `m2_l02`, `m3_l04`, `m3_x05`, `m4_x01`, `m4_l01` |
| F4 | Name resolution against the schema (unknown table / column) with suggestions | `semantic.c`, `schema.c` | `invalid/m1_s01..04`, `m1_s11`, `m2_s01`, `m2_s02`, `m2_s08`, `m2_s12`, `m2_s13`, `m2_s15` |
| F5 | Type checking of comparisons (INTEGER/DECIMAL vs TEXT) | `semantic.c: check_comparison` | `invalid/m1_s05..10`, `valid/m1_04` |
| F6 | AST construction and tree display (`--ast`) showing operator precedence | `ast.c`, `parser.y` | `cli/ast_tree_precedence`, `cli/ast_insert_update_delete`, `valid/m1_05` |
| F7 | Report for valid statements (table, typed columns, normalised condition) | `semantic.c: semantic_print_summary` | `valid/m1_01`, `m1_07`, `m1_12`, `m2_01..04`, `m2_10` |
| F8 | Warnings for legal-but-suspicious SQL (duplicate column, constant condition, UPDATE/DELETE without WHERE) | `semantic.c` | `valid/m1_09`, `m1_10`, `m2_05`, `m2_07`, `m2_08`, `invalid/m2_s16` |
| F9 | INSERT / UPDATE / DELETE statements: grammar, AST and semantic checks | `parser.y`, `ast.c`, `semantic.c: check_insert`, `check_assignments` | `valid/m2_*`, `invalid/m2_*` |
| F10 | Value-to-column checks: value type fits column, INSERT value count, target column named twice | `semantic.c: check_value`, `check_insert`, `check_assignments` | `invalid/m2_s03..07`, `m2_s09`, `m2_s10`, `m2_s14`, `valid/m2_03` |

## Engineering checks (CLAUDE.md / MASTER_PROMPT.md)

| Check | Status | Evidence |
|---|---|---|
| Genuine Flex/Bison/C engine, no substitute parser, no hard-coded output | Met | all validation in `src/`; README example verified against real output |
| Grammar conflict-free | Met | `%expect 0` (build fails on any conflict); 0 conflicts in `build/parser.output` |
| Zero compiler warnings | Met | `-Wall -Wextra -Wpedantic -Wshadow -Wstrict-prototypes`; 0 warnings in `m4_build.log` |
| Memory safety / no leaks | Met (for all tested inputs) | `make asan`: 157/157 under ASan+UBSan+LSan, no reports (`m4_asan.log`); each sanitizer alone 157/157 with 0 reports, each proved active by a canary (`m4_sanitizers.log`); Bison `%destructor` frees discarded values |
| Robustness on unexpected input | Met (crash-freedom only) | 27,564 generated inputs under ASan+UBSan+LSan: 0 crashes, hangs or reports, exit codes always 0–4 (`m4_robustness.log`); 16,882 of them were inputs without any SQL statement — disclosed in `TEST_REPORT.md` §12 and the M4 addendum |
| Test evidence measured, not estimated | Met | gcov line coverage of the 7 source files 89.44 %–100 %, each cross-checked (`m4_coverage.log`); test runner proved to catch planted mistakes (`m4_runner_selfcheck.log`); `docs/TEST_REPORT.md` |
| Bounded input | Met | 1 MiB input limit, identifier ≤ 63, string ≤ 255 — boundary tests `cli/input_*`, `cli/ident_*`, `cli/string_*` |
| Deterministic exit codes | Met | 0/1/2/3/4, first error decides; asserted in every test |
| Unsupported syntax reported honestly | Met | README "Not supported"; hint for JOIN/ORDER/NULL/... (`m1_x09`, `m1_x10`, `m2_x06`) |
| Reproducible build + documented commands | Met | `Makefile`, `README.md`, `scripts/verify.sh`, `scripts/qa.sh`, `scripts/test_matrix.sh` |
| Working milestones preserved | Met | git commits per milestone (M0 `a5ca616`, M1 `3325496`, M2 `942bc7e`, M3 `670a831`, then M4; hashes after the email-privacy rewrite); all 155 M0–M3 tests still pass unchanged |
| Demonstration verified against the real program | Met | every demo command (7 valid, 11 invalid/warning, 9 feature cases) re-run and compared with its recorded output (`scripts/demo_check.sh`, `m4_demo.log`); every `$` example in the M4 guides re-run and compared, and every relative link checked (`scripts/doc_check.sh`, `m4_docs.log`) |
| Student exercises actually work | Met | all three exercises in `docs/EXERCISES.md` were dry-run again after M2 on a temporary copy: A builds and shows `KEYWORD LIMIT` (128/128 still pass); B fails with 6 shift/reduce conflicts in 3 states as described; C passes 130/130 with the correct `-- at:` answer; the bonus breaks exactly the 3 tests named. M4: the answers to the executable exercises in `docs/PRACTICE_EXERCISES.md` were compared with real runs (exercise 12 is marked conceptual) |

## Open items
* Confirm with the instructor: topic uniqueness, AI-assistance policy.
* The group records its own contributions (`TEAM_ROLES.md` §6) and rehearses the demo (`DEMO_SCRIPT.md`).
* M4 (demonstration and viva preparation) is the last planned milestone; nothing further is planned.
