# QueryGuard — Stage 0 Plan (design + roadmap)

*A Mini SQL Compiler with Syntax Validation and Semantic Error Detection*
Status: **PLAN ONLY — no compiler code written or built yet.** Date: 2026-12-06. Demo: 2026-12-07.

---

## 1. Guideline compliance targets (from `docs/PROJECT GUIDELINES.pdf`, both pages read)

| # | Requirement (PDF) | How QueryGuard meets it | Evidence to produce |
|---|---|---|---|
| R1 | Group of exactly 3, distinct topic | *Group must confirm with instructor* ("Mini SQL Query Validator" is a listed suggestion, so another group may pick it too) | Instructor confirmation |
| R2 | ≥1 Flex `.l`, ≥1 Bison `.y`, C for semantics | `src/lexer.l`, `src/parser.y`, `src/semantic.c`, `src/schema.c`, `src/ast.c`, `src/main.c` | Source files + build log |
| R3 | ≥5 meaningful token categories | 7 categories (§3) | `--tokens` output |
| R4 | ≥5 meaningful grammar productions | ~20 productions (§4) | `parser.y`, `docs/GRAMMAR.md` |
| R5 | ≥3 functional features beyond printing tokens | 6 features (§6) | Test cases per feature |
| R6 | Useful output for valid, informative errors for invalid | Statement summary + categorized, located diagnostics with hints | Test report |
| R7 | ≥5 valid + ≥5 invalid demo cases | ~12 valid + ~15 invalid automated cases | `make test` output |
| R8 | Build and run with Flex, Bison, GCC | GNU toolchain in WSL Ubuntu 24.04 via `Makefile` | Clean build log with versions |
| R9 | Not token-recognition only | Full lexer → parser → AST → semantic pipeline | Demo |
| R10 | All 3 members participate, explain tokens/grammar/integration | Module ownership + exercises (§10) | *Members' own work — not claimed by Claude* |

---

## 2. Architecture

```
  input (.sql file or stdin)
          │
          ▼
  ┌───────────────┐  tokens + line/col   ┌────────────────┐   AST    ┌──────────────────┐
  │ lexer.l (Flex)│ ───────────────────▶ │ parser.y (Bison)│ ───────▶ │ semantic.c (C)   │
  │ lexical errors│                      │ syntax errors,  │          │ uses schema.c    │
  └───────────────┘                      │ error recovery  │          │ semantic errors  │
                                         └────────────────┘          └──────────────────┘
                                                  │                           │
                                                  └──────── diag.c ◀──────────┘
                                                  (category, line, col, counts → exit code)
                                                             │
                                                         main.c (CLI flags, report, exit status)
```

Key decision: **parse into a small AST, then run a separate semantic pass.** This mirrors the textbook
front-end phases (lexical → syntax → semantic), keeps Bison actions short, and lets each member own one phase.

### Planned file layout
```
QueryGuard/
├── Makefile                  # FLEX/BISON/CC configurable; all, clean, test, asan, demo
├── src/
│   ├── lexer.l               # tokens, keywords (case-insensitive), literals, line/col, lexical errors
│   ├── parser.y              # grammar, %locations, precedence, error recovery, builds AST
│   ├── ast.h / ast.c         # node structs, constructors, tree printer, free
│   ├── schema.h / schema.c   # predefined read-only schema (static C tables)
│   ├── semantic.h / semantic.c # table/column/type/arity/duplicate checks
│   ├── diag.h / diag.c       # uniform diagnostics + error counters
│   └── main.c                # CLI: [--tokens] [--ast] [--schema] [file]; exit codes
├── tests/
│   ├── valid/*.sql  invalid/*.sql   # each file states `-- expect: <exit> <CATEGORY>`
│   └── run_tests.sh          # asserts exit code AND category, writes summary
└── docs/  README, GRAMMAR.md, PROGRESS.md, TEST_REPORT.md, DEMO_SCRIPT.md, VIVA.md
```
Generated files (`build/parser.tab.c/.h`, `build/lex.yy.c`, binary) go in `build/` and are never hand-edited.

---

## 3. Token categories (Flex)

| Category | Tokens | Examples |
|---|---|---|
| 1. Keyword | SELECT FROM WHERE INSERT INTO VALUES UPDATE SET DELETE AND OR NOT | `select`, `Select` (case-insensitive) |
| 2. Identifier | `[A-Za-z_][A-Za-z0-9_]*`, max 63 chars | `students`, `cgpa` |
| 3. Integer literal | `-?[0-9]+` | `20`, `-5` |
| 4. Decimal literal | `-?[0-9]+\.[0-9]+` | `3.75` |
| 5. String literal | single-quoted, `''` = escaped quote, no raw newline | `'Rahim'`, `'O''Brien'` |
| 6. Comparison operator | `= <> != < > <= >=` | |
| 7. Delimiter / punctuation | `, ; ( ) *` | |
| (skipped) | whitespace incl. `\r`, `-- line comments` | |

Lexical errors detected: invalid character (`@ # $ ...`), unterminated string, malformed number (`12abc`),
double-quoted text (hint: use single quotes), over-long identifier.

---

## 4. Grammar (Bison, LALR(1))

```
program        : stmt_list
stmt_list      : statement | stmt_list statement
statement      : select_stmt ';' | insert_stmt ';' | update_stmt ';' | delete_stmt ';'
               | error ';'                       /* recover, keep checking next statement */

select_stmt    : SELECT select_list FROM IDENT opt_where
select_list    : '*' | column_list
column_list    : IDENT | column_list ',' IDENT

insert_stmt    : INSERT INTO IDENT opt_columns VALUES '(' value_list ')'
opt_columns    : %empty | '(' column_list ')'
value_list     : literal | value_list ',' literal

update_stmt    : UPDATE IDENT SET assign_list opt_where
assign_list    : assignment | assign_list ',' assignment
assignment     : IDENT '=' literal

delete_stmt    : DELETE FROM IDENT opt_where

opt_where      : %empty | WHERE condition
condition      : condition OR condition
               | condition AND condition
               | NOT condition
               | '(' condition ')'
               | comparison
comparison     : operand comp_op operand
operand        : IDENT | literal
literal        : INT_LIT | DEC_LIT | STR_LIT
comp_op        : '=' | NE | '<' | '>' | LE | GE
```
Precedence (lowest → highest): `%left OR`, `%left AND`, `%right NOT` — so `a OR b AND c` = `a OR (b AND c)`.
Target: **0 shift/reduce and 0 reduce/reduce conflicts**, verified with `bison -Wall`.
Every statement must end with `;`; anything after the last valid statement that is not a statement is a syntax error (no silent trailing junk).

Explicitly **unsupported** (reported as syntax errors, documented): JOIN, GROUP BY, ORDER BY, LIMIT,
subqueries, arithmetic expressions, functions/aggregates, NULL / IS NULL, LIKE/IN/BETWEEN, aliases, DDL (CREATE/DROP).
Stretch only if the core is finished and tested: `ORDER BY col [ASC|DESC]`.

---

## 5. Predefined schema (read-only, compiled into `schema.c`)

```
students    (id INTEGER, name TEXT, age INTEGER, cgpa DECIMAL, dept TEXT)
courses     (id INTEGER, title TEXT, credits INTEGER)
enrollments (student_id INTEGER, course_id INTEGER, grade TEXT)
```
Table and column names are matched case-insensitively. No database is connected and no SQL is executed.

---

## 6. Semantic analysis strategy (C, over the AST)

| Check | Applies to | Severity |
|---|---|---|
| S1 Unknown table | all statements | error |
| S2 Unknown column (in select list, WHERE, INSERT column list, SET) | all | error |
| S3 Type compatibility of comparisons (numeric vs numeric, TEXT vs TEXT; column-vs-column too) | WHERE | error |
| S4 Value/column type compatibility (INTEGER ← INT only; DECIMAL ← INT/DEC; TEXT ← STRING) | INSERT, SET | error |
| S5 INSERT arity: #values ≠ #columns (explicit list, or all table columns) | INSERT | error |
| S6 Duplicate target column | INSERT list, SET list | error |
| S7 UPDATE/DELETE without WHERE affects every row | UPDATE, DELETE | warning (exit stays 0) |

Functional features (R5): **(F1)** lexical analysis with token table (`--tokens`), **(F2)** syntax validation with
line/column errors and multi-statement error recovery, **(F3)** schema-based semantic checking S1–S7,
**(F4)** AST / parse-tree display (`--ast`), **(F5)** per-statement summary of valid queries (type, table, columns, conditions),
**(F6)** warnings for risky-but-valid statements.

### Diagnostic format and exit codes
```
error[SEMANTIC] line 1, col 8: unknown column 'gpa' in table 'students'
  hint: available columns: id, name, age, cgpa, dept
```
| Exit | Meaning |
|---|---|
| 0 | every statement valid (warnings allowed) |
| 1 | lexical error (first error found) |
| 2 | syntax error |
| 3 | semantic error |
| 4 | usage / file cannot be opened / empty input |

Rule: exit code = category of the **first** error reported (deterministic). A lexical error suppresses the
duplicate syntax error it causes. Semantic analysis only runs on statements that parsed successfully.

### Safety / memory
Strings are `strdup`'d in the lexer and owned by the AST; each AST is freed after analysis; Bison `%destructor`
frees values discarded during error recovery. Fixed limits (identifier 63 chars, string literal 255 chars) are
reported as errors, never overflowed. Build is checked with `-Wall -Wextra` and an AddressSanitizer target.

---

## 7. Testing strategy (`compiler-testing` skill)

Each test file states its expectation, e.g. `-- expect: 3 SEMANTIC`. `tests/run_tests.sh` checks **exit code and
error category**, never just "some output". Planned ~27 cases:

* **Valid (~12):** SELECT *, SELECT columns, WHERE with each operator, AND/OR/NOT/parentheses precedence,
  INSERT with and without column list, DECIMAL column ← INT value, UPDATE multiple SET, DELETE with WHERE,
  mixed-case keywords, comments + multiple statements, UPDATE without WHERE (warning, exit 0).
* **Lexical (4):** `@` invalid char, unterminated string, `12abc`, double-quoted string.
* **Syntax (5):** missing FROM, missing `;`, trailing junk after `;`, `SELECT FROM students;`, unsupported `JOIN`.
* **Semantic (7):** unknown table, unknown column, TEXT vs number comparison, INSERT too few / too many values,
  INTEGER column ← DECIMAL value, duplicate column in INSERT/SET.
* **Robustness:** empty input, file not found, CRLF line endings, error recovery reports two errors in one file.
* `make asan` re-runs the suite under AddressSanitizer/UBSan. Results go to `docs/TEST_REPORT.md` — only observed results.

---

## 8. Environment decision

* Windows host has **no** Flex/Bison/GCC/Make. WSL **Ubuntu 24.04** exists but also has none installed.
* Decision: build in **WSL Ubuntu** (real GNU toolchain, sanitizers, matches lab Linux machines). Project stays on
  the Windows disk and is reached from WSL at `/mnt/c/Users/hp/Desktop/QueryGuard/QueryGuard_Claude_Setup`.
* Install (user runs it — requires the user's sudo password):
  `sudo apt-get update && sudo apt-get install -y build-essential flex bison`
* Fallback if WSL is unusable in the lab: MSYS2 (`pacman -S mingw-w64-ucrt-x86_64-gcc flex bison make`). Not needed now.
* All text files use LF line endings; the lexer also accepts CRLF input.

---

## 9. Roadmap (today → demo)

| Milestone | Scope | Exit criterion | Est. |
|---|---|---|---|
| M0 Setup | toolchain install, `git init`, skeleton, Makefile, empty build | `make` runs flex+bison+gcc with versions logged | 20 min |
| M1 Core CLI | lexer, SELECT/FROM/WHERE grammar, schema, S1–S3, diagnostics, exit codes | 6 SELECT tests pass; **git checkpoint** | 1.5 h |
| M2 Full subset | INSERT/UPDATE/DELETE, AND/OR/NOT/parens, S4–S7, error recovery, `--tokens`, `--ast` | 0 Bison conflicts, 0 warnings; checkpoint | 1.5 h |
| M3 Evidence | ~27 tests, runner, ASan run, TEST_REPORT.md | all observed passing; checkpoint | 1 h |
| M4 Handover | README, GRAMMAR.md, DEMO_SCRIPT.md, VIVA.md, member exercises, guideline audit | `lab-demo-audit` checklist complete | 1 h |
| M5 (optional) | local web UI calling the real binary | only if M1–M4 done and stable — **recommended to skip** | — |

If time runs short, M1 + M2 alone already satisfy every numeric requirement of the PDF.

---

## 10. Team split (suggested ownership — each member must write/modify and explain their part)

| Member | Owns | Must be able to explain | Hands-on exercise |
|---|---|---|---|
| A — Lexical | `lexer.l`, token table | regex rules, longest match, case-insensitivity, line/col tracking, lexical errors | Add a `LIMIT` keyword token; add a test for an invalid char |
| B — Syntax | `parser.y`, `ast.c` | productions, precedence of AND/OR/NOT, LALR conflicts, `error` recovery, AST building | Add `ORDER BY col` production; show `--ast` for it |
| C — Semantic & QA | `schema.c`, `semantic.c`, tests | symbol table (schema), type rules, arity check, exit codes, test runner | Add a new table to the schema plus one valid and one invalid test |

Everyone: build from clean, run the demo script, and answer the shared viva questions. Names and actual
contributions are left blank until the group fills them in truthfully.

---

## 11. Demo plan (3–5 min)
1. `make clean && make` — show real flex/bison/gcc commands and versions.
2. `./queryguard --schema`.
3. Five valid queries (SELECT with AND/OR, INSERT, UPDATE, DELETE, mixed case) → summaries; one with `--tokens --ast`.
4. Five+ invalid: `@` (lexical), unterminated string (lexical), missing FROM (syntax), unknown column (semantic),
   type mismatch (semantic), INSERT arity (semantic) — show category, line/col, hint, exit code (`echo $?`).
5. A multi-statement file showing error recovery.
6. `make test` → summary line.

## 12. Open items for the group
* Confirm with the instructor: topic is distinct from other groups; AI-assistance policy.
* Approve the WSL toolchain install (you must type the sudo password yourself).
* Recommended: `git init` in the project folder for milestone checkpoints (local only, nothing pushed).
