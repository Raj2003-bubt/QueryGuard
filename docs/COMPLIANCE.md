# QueryGuard — Guideline Compliance Audit

Source of requirements: `docs/PROJECT GUIDELINES.pdf` (both pages). Status as of **Milestone M1, 2026-12-06**.
Every "Met" row points at evidence that was actually produced. Evidence logs: `docs/evidence/m1_*.log`
(regenerate with `bash scripts/verify.sh m1` in WSL/Linux).

## Mandatory requirements (PDF §2)

| # | Requirement | Status | Evidence |
|---|---|---|---|
| R1 | Exactly three students per group, distinct topic | **Group must confirm** | Not verifiable by software. "Mini SQL Query Validator" is a *suggested* topic in the PDF, so another group may choose it — confirm with the instructor. |
| R2 | At least one Flex `.l` file | Met | `src/lexer.l` |
| R2 | At least one Bison `.y` file | Met | `src/parser.y` |
| R2 | C code for semantic actions / processing | Met | `src/semantic.c`, `src/schema.c`, `src/ast.c`, `src/diag.c`, `src/main.c`; Bison actions build the AST |
| R3 | ≥ 5 meaningful token categories | Met — **7** | KEYWORD, IDENTIFIER, INTEGER, DECIMAL, STRING, OPERATOR, DELIMITER (`lexer.l` header; `--tokens` output; test `cli/tokens_table`) |
| R3 | ≥ 5 meaningful grammar productions | Met — **29** productions, 12 non-terminals, 45 LALR states | `src/parser.y`; Bison report `build/parser.output` (rules 1–29) |
| R4 | ≥ 3 functional features beyond printing tokens | Met — **8** | see feature table below |
| R5 | Useful results for valid input | Met | per-statement report: table, typed columns, fully-parenthesised condition, comparisons checked (tests `valid/m1_*` with `-- contains:` assertions) |
| R5 | Informative messages for invalid input | Met | `error[CATEGORY] line L, col C: message` + hints; exact locations asserted by `-- at:` in 16 tests |
| R6 | Demonstrate ≥ 5 valid and ≥ 5 invalid cases | Met — **17 valid, 44 invalid** test files, plus 21 command-line tests | `docs/evidence/m1_tests.log`: 82/82 passed |
| R7 | Build and run with Flex, Bison and GCC | Met | `docs/evidence/m1_build.log`: flex 2.6.4, GNU Bison 3.8.2, GNU gcc 13.3.0, GNU Make 4.3 in WSL Ubuntu 24.04; 0 warnings, 0 conflicts |

## Important instructions (PDF §4)

| Instruction | Status | Evidence / action |
|---|---|---|
| Not a token-recognition-only program | Met | lexical → syntax (AST) → semantic pipeline; semantic tests `invalid/m1_s*` |
| All three members participate in design, coding, testing, demonstration | **Group responsibility** | `docs/EXERCISES.md` gives each member hands-on tasks. Contributions must be recorded truthfully by the group — Claude does not record or invent them. |
| No copied implementations / misrepresented contributions | **Group responsibility** | Code written for this project in this repository (git history). Confirm the instructor's AI-assistance policy and disclose AI assistance as required. |
| Every member can explain tokens, grammar, integration, functionality | **Group responsibility** | `docs/EXERCISES.md`; viva Q&A planned for M4 |

## Functional features (R4)

| # | Feature | Where | Tests |
|---|---|---|---|
| F1 | Token table with category, position and lexeme (`--tokens`) | `lexer.l: lexer_print_tokens` | `cli/tokens_table`, `cli/tokens_error_reported_once` |
| F2 | Syntax validation with exact "expecting ..." messages (LAC) and line/column | `parser.y` | `invalid/m1_x*`, `invalid/m0_04..07` |
| F3 | Error recovery: continues after a bad statement, reports all of them | `parser.y: error ';'`, `lexer.l` yyless | `m0_07`, `m1_l02`, `m1_l04`, `m1_s12`, `m1_x17` |
| F4 | Name resolution against the schema (unknown table / column) with suggestions | `semantic.c`, `schema.c` | `invalid/m1_s01..04`, `m1_s11` |
| F5 | Type checking of comparisons (INTEGER/DECIMAL vs TEXT) | `semantic.c: check_comparison` | `invalid/m1_s05..10`, `valid/m1_04` |
| F6 | AST construction and tree display (`--ast`) showing operator precedence | `ast.c`, `parser.y` | `cli/ast_tree_precedence`, `valid/m1_05` |
| F7 | Report for valid statements (table, typed columns, normalised condition) | `semantic.c: semantic_print_summary` | `valid/m1_01`, `m1_07`, `m1_12` |
| F8 | Warnings for legal-but-suspicious SQL (duplicate column, constant condition) | `semantic.c` | `valid/m1_09`, `m1_10` |

## Engineering checks (CLAUDE.md / MASTER_PROMPT.md)

| Check | Status | Evidence |
|---|---|---|
| Genuine Flex/Bison/C engine, no substitute parser, no hard-coded output | Met | all validation in `src/`; README example verified against real output |
| Grammar conflict-free | Met | `%expect 0` (build fails on any conflict); 0 conflicts in `build/parser.output` |
| Zero compiler warnings | Met | `-Wall -Wextra -Wpedantic -Wshadow -Wstrict-prototypes`; 0 warnings in `m1_build.log` |
| Memory safety / no leaks | Met (for all tested inputs) | `make asan`: 82/82 under ASan+UBSan+LSan, no reports (`m1_asan.log`); Bison `%destructor` frees discarded values |
| Bounded input | Met | 1 MiB input limit, identifier ≤ 63, string ≤ 255 — boundary tests `cli/input_*`, `cli/ident_*`, `cli/string_*` |
| Deterministic exit codes | Met | 0/1/2/3/4, first error decides; asserted in every test |
| Unsupported syntax reported honestly | Met | README "Not supported"; hint for JOIN/ORDER/... (`m1_x09`, `m1_x10`) |
| Reproducible build + documented commands | Met | `Makefile`, `README.md`, `scripts/verify.sh` |
| Working milestones preserved | Met | git commits per milestone (M0 `a5ca616`, M1 `3325496`; hashes after the email-privacy rewrite) |
| Student exercises actually work | Met | all three exercises in `docs/EXERCISES.md` were dry-run on a temporary copy: A builds and shows `KEYWORD LIMIT`; B fails with 6 shift/reduce conflicts as described; C passes 84/84 |

## Open items
* Confirm with the instructor: topic uniqueness, AI-assistance policy.
* M2: INSERT / UPDATE / DELETE, arity, duplicate target columns, value/column types.
* M4: grammar/token reference document, demo script, viva Q&A.
