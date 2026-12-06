# QueryGuard — A Mini SQL Compiler with Syntax Validation and Semantic Error Detection

Compiler Design Lab project: a compiler **front end** for a small SQL subset, built with
**Flex** (lexical analysis), **Bison** (syntax analysis) and **C** (semantic analysis).
It validates SQL against a predefined schema; it does **not** execute SQL or connect to a database.

> Status: **Milestone M3** — SELECT, INSERT, UPDATE and DELETE with AST, schema/symbol table
> and semantic checks; 155 regression tests, sanitizer- and coverage-checked.
> Test report: `docs/TEST_REPORT.md`; every test: `docs/TEST_MATRIX.md`. Progress: `docs/PROGRESS.md`.
> Requirement-to-evidence audit: `docs/COMPLIANCE.md`. Design: `docs/STAGE0_PLAN.md`.

## Build and run (Linux or WSL Ubuntu)

```bash
sudo apt-get install -y build-essential flex bison   # once
make                    # flex + bison + gcc  ->  ./queryguard
make test               # regression tests
make asan               # same tests under AddressSanitizer + UBSan + LeakSanitizer
bash scripts/verify.sh m3   # all of the above, with evidence logs in docs/evidence/
make qa                 # each sanitizer alone, robustness inputs, gcov coverage (~15 min)
make clean
```
From Windows PowerShell, run the same commands through WSL, e.g.
`wsl -d Ubuntu --cd /mnt/c/Users/hp/Desktop/QueryGuard/QueryGuard_Claude_Setup -- make test`.

```bash
./queryguard file.sql                 # check a script
echo "SELECT name FROM students WHERE cgpa >= 3.5;" | ./queryguard   # or stdin
./queryguard --tokens file.sql        # also print the token table
./queryguard --ast file.sql           # also print each statement's syntax tree
./queryguard --schema                 # print the predefined schema
```

Example:
```
$ echo "SELECT name, gpa FROM students WHERE dept = 3;" | ./queryguard
error[SEMANTIC] line 1, col 14: unknown column 'gpa' in table 'students'
  hint: did you mean 'cgpa'?
error[SEMANTIC] line 1, col 43: type mismatch: cannot compare column 'dept' (TEXT) with INTEGER literal 3
  hint: INTEGER/DECIMAL compare with numbers (no quotes); TEXT compares with 'quoted strings'
[stmt 1] line 1: SELECT -> INVALID (2 semantic errors)

Summary: 1 statement (0 valid, 1 invalid), 2 errors, 0 warnings -> INVALID
```

Example with INSERT, UPDATE and DELETE (`script.sql`):
```
INSERT INTO courses (id, title) VALUES (5, 'Compilers', 3);
UPDATE students SET cgpa = 3.9 WHERE id = 1;
DELETE FROM enrollments;
```
```
$ ./queryguard script.sql
error[SEMANTIC] line 1, col 33: INSERT has 3 values but 2 target columns
  hint: give exactly one value for each listed column
[stmt 1] line 1: INSERT -> INVALID (1 semantic error)
[stmt 2] line 2: UPDATE -> VALID
    table   : students
    set     : cgpa DECIMAL <- 3.9
    where   : id = 1
    checked : 1 comparison, all types compatible
warning line 3, col 1: DELETE without WHERE affects every row of table 'enrollments'
  hint: add a WHERE condition to limit which rows are deleted
[stmt 3] line 3: DELETE -> VALID
    table   : enrollments
    where   : (none) - every row is affected

Summary: 3 statements (2 valid, 1 invalid), 1 error, 1 warning -> INVALID
```

## Exit status
| Code | Meaning |
|---|---|
| 0 | all statements valid (warnings allowed) |
| 1 | the first error is lexical |
| 2 | the first error is a syntax error |
| 3 | the first error is semantic |
| 4 | usage / input error (bad option, missing file, empty input, input > 1 MiB) |

## Supported SQL (M2)

```
SELECT * | column {, column} FROM table [WHERE condition] ;
INSERT INTO table [( column {, column} )] VALUES ( literal {, literal} ) ;
UPDATE table SET column = literal {, column = literal} [WHERE condition] ;
DELETE FROM table [WHERE condition] ;
literal    := integer | decimal | 'string'

condition  := comparison | condition AND condition | condition OR condition
            | NOT condition | ( condition )
comparison := operand op operand        op: =  <>  !=  <  >  <=  >=
operand    := column | integer | decimal | 'string'
```
* Keywords are case-insensitive; table/column names are matched case-insensitively.
* Precedence: `NOT` > `AND` > `OR`; AND and OR group left-to-right. Parentheses override.
* Several statements per input, each ending with `;`. `-- comments` are ignored.
* Strings use single quotes; `''` inside a string is an escaped quote.
* Numbers may carry a leading minus written directly before the digits (`-5`, `-0.5`).
* INSERT adds one row. Without a column list, VALUES must give every column in schema order;
  with a list, exactly one value per listed column (the other columns are shown as "omitted").

**Not supported** (reported as errors, never silently accepted): multi-row `VALUES (...), (...)`,
`INSERT ... SELECT`, `DEFAULT`, column copies or arithmetic in SET (`SET a = b`, `a + 1`), JOIN, ORDER BY, GROUP BY, LIMIT, DISTINCT, aliases (AS), NULL / IS NULL, LIKE, IN, BETWEEN,
arithmetic, functions, sub-queries, chained comparisons (`1 < a < 5`), DDL (CREATE/DROP),
double-quoted strings, and empty statements (`;;`).

## Predefined schema
```
students    (id INTEGER, name TEXT, age INTEGER, cgpa DECIMAL, dept TEXT)
courses     (id INTEGER, title TEXT, credits INTEGER)
enrollments (student_id INTEGER, course_id INTEGER, grade TEXT)
```

## What is checked
| Phase | Checks |
|---|---|
| Lexical (Flex) | invalid characters, unterminated strings, malformed numbers (`12abc`), double-quoted text, identifiers > 63 chars, strings > 255 chars, non-ASCII outside strings |
| Syntax (Bison) | statement structure, missing/extra tokens, parentheses, operator precedence; reports what was expected; recovers at `;` and continues |
| Semantic (C) | unknown table, unknown column (with "did you mean" hints), comparison type compatibility (numbers with numbers, TEXT with TEXT); a stored value fits its column (INTEGER <- integer, DECIMAL <- integer or decimal, TEXT <- 'string'); INSERT gives one value per target column; a target column is not named twice (INSERT column list, SET list) |
| Warnings | column selected twice, condition comparing two constants, UPDATE or DELETE without WHERE (changes every row) |

## Project layout
```
src/lexer.l        Flex scanner: tokens, locations, lexical errors, --tokens table
src/parser.y       Bison grammar (LALR(1) + LAC), builds the AST, error recovery
src/ast.[ch]       AST node types, constructors, destructors, tree printer
src/schema.[ch]    predefined schema = symbol table; case-insensitive look-up, suggestions
src/semantic.[ch]  semantic analysis of each statement; report for valid statements
src/diag.[ch]      uniform diagnostics; first error category = exit code
src/frontend.h     interface between main.c and the generated scanner/parser
src/main.c         command-line driver
tests/             valid/ and invalid/ .sql cases (with expectations) + run_tests.sh
scripts/verify.sh  clean build + warnings/conflicts + tests + sanitizers, saves evidence
scripts/qa.sh      each sanitizer alone, robustness inputs, gcov coverage, saves evidence
scripts/test_matrix.sh      regenerates docs/TEST_MATRIX.md from a fresh run
scripts/runner_selfcheck.sh proves the test runner catches wrong expectations
docs/              plan, progress log, compliance audit, test report + matrix, exercises, evidence logs
```
