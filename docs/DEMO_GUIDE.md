# QueryGuard — Live Demonstration Guide

This guide lists **every command used in the lab demonstration**, with the exact output and exit status
of the real program. The timed scripts (3-minute, 8–10-minute, full) are in [DEMO_SCRIPT.md](DEMO_SCRIPT.md).

Every case here is re-run automatically by
```bash
bash scripts/demo_check.sh m4
```
which compares each output with `examples/expected/<case>.txt` and checks the exit status. The last
recorded run is `docs/evidence/m4_demo.log` (27/27 passed). **Run it once before the demo**: if it says
`DEMO: 27/27 passed`, every output below will appear exactly as shown.

---

## 0. Before the demo (5 minutes, once)

All commands run in an **Ubuntu (WSL) terminal**, not in PowerShell. Open it with `wsl -d Ubuntu`
from PowerShell, or from the Start menu ("Ubuntu").

```bash
cd /mnt/c/Users/hp/Desktop/QueryGuard/QueryGuard_Claude_Setup   # or: cd QueryGuard  (a fresh clone)
make versions          # shows flex 2.6.4, bison 3.8.2, gcc 13.3.0, make 4.3
make clean && make     # Bison -> Flex -> GCC; must end without any "warning"
make test              # RESULT: 157/157 passed, 0 failed
bash scripts/demo_check.sh m4   # DEMO: 27/27 passed
clear
```
Fresh copy from GitHub, if needed: `git clone https://github.com/Raj2003-bubt/QueryGuard.git`, then
`cd QueryGuard`.

How to read the results:
* `[stmt N] line L: KIND -> VALID` + details means the statement passed all three phases.
* `error[LEXICAL|SYNTAX|SEMANTIC] line L, col C: …` + `hint:` shows where the mistake is and how to fix it.
* `warning …` means legal but suspicious; it does not make the statement invalid.
* The last line is always `Summary: …`.
* Show the exit status with `echo $?` **immediately** after a command:
  0 valid, 1 lexical, 2 syntax, 3 semantic, 4 usage error. The first error decides it.

---

## A. Valid queries

### V1. SELECT *
```
$ echo "SELECT * FROM students;" | ./queryguard
[stmt 1] line 1: SELECT -> VALID
    table   : students
    columns : * = id, name, age, cgpa, dept

Summary: 1 statement (1 valid, 0 invalid), 0 errors, 0 warnings -> VALID
```
Exit status **0**. *Observe:* `*` is expanded to the real column list taken from the schema.
*Modules:* lexer → parser (`select_list : '*'`) → semantic (`semantic_print_summary()`).

### V2. SELECT specific columns
```
$ echo "SELECT name, cgpa FROM students;" | ./queryguard
[stmt 1] line 1: SELECT -> VALID
    table   : students
    columns : name TEXT, cgpa DECIMAL

Summary: 1 statement (1 valid, 0 invalid), 0 errors, 0 warnings -> VALID
```
Exit status **0**. *Observe:* each column is shown with its type from the symbol table.
*Modules:* parser (`column_list`), semantic (`check_select_list()` → `resolve_column()`), schema.

### V3. SELECT with WHERE
```
$ echo "SELECT name, dept FROM students WHERE cgpa >= 3.5 AND dept = 'CSE';" | ./queryguard
[stmt 1] line 1: SELECT -> VALID
    table   : students
    columns : name TEXT, dept TEXT
    where   : (cgpa >= 3.5 AND dept = 'CSE')
    checked : 2 comparisons, all types compatible

Summary: 1 statement (1 valid, 0 invalid), 0 errors, 0 warnings -> VALID
```
Exit status **0**. *Observe:* the condition is printed fully parenthesised (what the parser built), and both
comparisons were type-checked (DECIMAL vs decimal, TEXT vs string).
*Modules:* parser (`condition`, precedence), semantic (`check_condition()`, `check_comparison()`).

### V4. INSERT
```
$ echo "INSERT INTO students (id, name, age, cgpa, dept) VALUES (7, 'Rahim', 21, 3.75, 'CSE');" | ./queryguard
[stmt 1] line 1: INSERT -> VALID
    table   : students
    values  : id INTEGER <- 7, name TEXT <- 'Rahim', age INTEGER <- 21, cgpa DECIMAL <- 3.75, dept TEXT <- 'CSE'

Summary: 1 statement (1 valid, 0 invalid), 0 errors, 0 warnings -> VALID
```
Exit status **0**. *Observe:* every value is paired with its column and type.
*Modules:* parser (`insert_stmt`), semantic (`check_insert()`, `check_value()`).

### V5. UPDATE
```
$ echo "UPDATE students SET cgpa = 3.9 WHERE id = 7;" | ./queryguard
[stmt 1] line 1: UPDATE -> VALID
    table   : students
    set     : cgpa DECIMAL <- 3.9
    where   : id = 7
    checked : 1 comparison, all types compatible

Summary: 1 statement (1 valid, 0 invalid), 0 errors, 0 warnings -> VALID
```
Exit status **0**. *Modules:* parser (`update_stmt`, `assignment`), semantic (`check_assignments()`).

### V6. DELETE
```
$ echo "DELETE FROM enrollments WHERE grade = 'F';" | ./queryguard
[stmt 1] line 1: DELETE -> VALID
    table   : enrollments
    where   : grade = 'F'
    checked : 1 comparison, all types compatible

Summary: 1 statement (1 valid, 0 invalid), 0 errors, 0 warnings -> VALID
```
Exit status **0**. *Modules:* parser (`delete_stmt`), semantic (`check_condition()`).

### V7. A whole script of valid statements (`examples/demo_valid.sql`)
```
$ ./queryguard examples/demo_valid.sql
[stmt 1] line 6: SELECT -> VALID
    table   : students
    columns : * = id, name, age, cgpa, dept
[stmt 2] line 9: SELECT -> VALID
    table   : students
    columns : name TEXT, cgpa DECIMAL
[stmt 3] line 12: SELECT -> VALID
    table   : students
    columns : name TEXT, dept TEXT
    where   : (cgpa >= 3.5 AND dept = 'CSE')
    checked : 2 comparisons, all types compatible
[stmt 4] line 15: SELECT -> VALID
    table   : courses
    columns : title TEXT
    where   : (credits > 2 OR (NOT id = 1))
    checked : 2 comparisons, all types compatible
[stmt 5] line 18: INSERT -> VALID
    table   : students
    values  : id INTEGER <- 7, name TEXT <- 'Rahim', age INTEGER <- 21, cgpa DECIMAL <- 3.75, dept TEXT <- 'CSE'
[stmt 6] line 21: INSERT -> VALID
    table   : courses
    values  : id INTEGER <- 5, title TEXT <- 'Compilers', credits INTEGER <- 3
[stmt 7] line 24: UPDATE -> VALID
    table   : students
    set     : cgpa DECIMAL <- 3.9, dept TEXT <- 'EEE'
    where   : id = 7
    checked : 1 comparison, all types compatible
[stmt 8] line 27: DELETE -> VALID
    table   : enrollments
    where   : grade = 'F'
    checked : 1 comparison, all types compatible

Summary: 8 statements (8 valid, 0 invalid), 0 errors, 0 warnings -> VALID
```
Exit status **0**. *Observe:* line numbers refer to the file (comments are skipped but counted as lines).
Show the file first: `cat examples/demo_valid.sql`.

---

## B. Invalid queries

### I1. Invalid character (LEXICAL)
```
$ echo "SELECT name FROM students WHERE age > 20 & cgpa > 3.0;" | ./queryguard
error[LEXICAL] line 1, col 42: invalid character '&'

Summary: 1 statement (0 valid, 1 invalid), 1 error, 0 warnings -> INVALID
```
Exit status **1**. *Observe:* the exact column of `&` (42); there is only one message, because the parser
stays silent for a token the lexer already reported. *Module:* `lexer.l`, rule `.` (any other character).

### I2. Missing semicolon (SYNTAX)
```
$ echo "SELECT * FROM students" | ./queryguard
error[SYNTAX] line 2, col 1: unexpected end of file, expecting WHERE or ';'

Summary: 1 statement (0 valid, 1 invalid), 1 error, 0 warnings -> INVALID
```
Exit status **2**. *Observe:* the parser says what it expected at that point (`WHERE` or `;`). The error is
on line 2, col 1: `echo` adds a newline, so the input ends at the start of line 2.
*Module:* `parser.y` (`yyerror()`, LAC "expecting" list), `lexer.l` `<<EOF>>` rule for the position.

### I3. Malformed SQL (SYNTAX)
```
$ echo "SELECT name FROM WHERE age > 20;" | ./queryguard
error[SYNTAX] line 1, col 18: unexpected WHERE, expecting identifier

Summary: 1 statement (0 valid, 1 invalid), 1 error, 0 warnings -> INVALID
```
Exit status **2**. *Observe:* the table name is missing after FROM. *Module:* `parser.y`, rule
`select_stmt : SELECT select_list FROM IDENT opt_where`.

### I4. Unknown table (SEMANTIC)
```
$ echo "SELECT * FROM student;" | ./queryguard
error[SEMANTIC] line 1, col 15: unknown table 'student'
  hint: did you mean 'students'?
[stmt 1] line 1: SELECT -> INVALID (1 semantic error)

Summary: 1 statement (0 valid, 1 invalid), 1 error, 0 warnings -> INVALID
```
Exit status **3**. *Observe:* the syntax is correct; only the schema knows that `student` does not exist.
The suggestion comes from an edit-distance search. *Modules:* `semantic.c: report_unknown_table()`,
`schema.c: schema_find_table()`, `schema_suggest_table()`.

### I5. Unknown column (SEMANTIC)
```
$ echo "SELECT name, gpa FROM students;" | ./queryguard
error[SEMANTIC] line 1, col 14: unknown column 'gpa' in table 'students'
  hint: did you mean 'cgpa'?
[stmt 1] line 1: SELECT -> INVALID (1 semantic error)

Summary: 1 statement (0 valid, 1 invalid), 1 error, 0 warnings -> INVALID
```
Exit status **3**. *Module:* `semantic.c: resolve_column()` + `schema.c: schema_find_column()`.

### I6. Data type mismatch (SEMANTIC)
```
$ echo "SELECT name FROM students WHERE dept = 3;" | ./queryguard
error[SEMANTIC] line 1, col 38: type mismatch: cannot compare column 'dept' (TEXT) with INTEGER literal 3
  hint: INTEGER/DECIMAL compare with numbers (no quotes); TEXT compares with 'quoted strings'
[stmt 1] line 1: SELECT -> INVALID (1 semantic error)

Summary: 1 statement (0 valid, 1 invalid), 1 error, 0 warnings -> INVALID
```
Exit status **3**. *Observe:* the column points at the operator `=`. *Module:* `semantic.c:
check_comparison()`, `types_compatible()`.

### I7. Invalid INSERT values: wrong number of values (SEMANTIC)
```
$ echo "INSERT INTO courses VALUES (5, 'Compilers');" | ./queryguard
error[SEMANTIC] line 1, col 21: INSERT has 2 values but 3 target columns
  hint: without a column list, VALUES must give all 3 columns of 'courses' in order: id, title, credits
[stmt 1] line 1: INSERT -> INVALID (1 semantic error)

Summary: 1 statement (0 valid, 1 invalid), 1 error, 0 warnings -> INVALID
```
Exit status **3**. *Module:* `semantic.c: check_insert()` (S5).

### I8. Invalid INSERT values: wrong type (SEMANTIC)
```
$ echo "INSERT INTO students (id, name) VALUES ('7', 'Rahim');" | ./queryguard
error[SEMANTIC] line 1, col 41: type mismatch: cannot store string literal '7' in column 'id' (INTEGER)
  hint: INTEGER columns take whole numbers without quotes, e.g. 20
[stmt 1] line 1: INSERT -> INVALID (1 semantic error)

Summary: 1 statement (0 valid, 1 invalid), 1 error, 0 warnings -> INVALID
```
Exit status **3**. *Module:* `semantic.c: check_value()`, `value_fits()` (S4).

### I9. UPDATE without WHERE (WARNING, still valid)
```
$ echo "UPDATE students SET cgpa = 4.0;" | ./queryguard
warning line 1, col 1: UPDATE without WHERE affects every row of table 'students'
  hint: add a WHERE condition to limit which rows are changed
[stmt 1] line 1: UPDATE -> VALID
    table   : students
    set     : cgpa DECIMAL <- 4.0
    where   : (none) - every row is affected

Summary: 1 statement (1 valid, 0 invalid), 0 errors, 1 warning -> VALID
```
Exit status **0**. **Say this clearly:** this is legal SQL, so QueryGuard does not reject it; it warns
because it is almost always a mistake. *Module:* `semantic.c: semantic_check()` (S7).

### I10. DELETE without WHERE (WARNING, still valid)
```
$ echo "DELETE FROM enrollments;" | ./queryguard
warning line 1, col 1: DELETE without WHERE affects every row of table 'enrollments'
  hint: add a WHERE condition to limit which rows are deleted
[stmt 1] line 1: DELETE -> VALID
    table   : enrollments
    where   : (none) - every row is affected

Summary: 1 statement (1 valid, 0 invalid), 0 errors, 1 warning -> VALID
```
Exit status **0**.

### I11. All mistakes in one file: error recovery (`examples/demo_invalid.sql`)
```
$ ./queryguard examples/demo_invalid.sql
error[LEXICAL] line 7, col 42: invalid character '&'
error[SYNTAX] line 10, col 18: unexpected WHERE, expecting identifier
error[SEMANTIC] line 13, col 15: unknown table 'student'
  hint: did you mean 'students'?
[stmt 3] line 13: SELECT -> INVALID (1 semantic error)
error[SEMANTIC] line 16, col 14: unknown column 'gpa' in table 'students'
  hint: did you mean 'cgpa'?
[stmt 4] line 16: SELECT -> INVALID (1 semantic error)
error[SEMANTIC] line 19, col 38: type mismatch: cannot compare column 'dept' (TEXT) with INTEGER literal 3
  hint: INTEGER/DECIMAL compare with numbers (no quotes); TEXT compares with 'quoted strings'
[stmt 5] line 19: SELECT -> INVALID (1 semantic error)
error[SEMANTIC] line 22, col 21: INSERT has 2 values but 3 target columns
  hint: without a column list, VALUES must give all 3 columns of 'courses' in order: id, title, credits
[stmt 6] line 22: INSERT -> INVALID (1 semantic error)
error[SEMANTIC] line 25, col 41: type mismatch: cannot store string literal '7' in column 'id' (INTEGER)
  hint: INTEGER columns take whole numbers without quotes, e.g. 20
[stmt 7] line 25: INSERT -> INVALID (1 semantic error)
warning line 28, col 1: UPDATE without WHERE affects every row of table 'students'
  hint: add a WHERE condition to limit which rows are changed
[stmt 8] line 28: UPDATE -> VALID
    table   : students
    set     : cgpa DECIMAL <- 4.0
    where   : (none) - every row is affected
warning line 31, col 1: DELETE without WHERE affects every row of table 'enrollments'
  hint: add a WHERE condition to limit which rows are deleted
[stmt 9] line 31: DELETE -> VALID
    table   : enrollments
    where   : (none) - every row is affected
error[SYNTAX] line 35, col 1: unexpected end of file, expecting WHERE or ';'

Summary: 10 statements (2 valid, 8 invalid), 8 errors, 2 warnings -> INVALID
```
Exit status **1**. *Observe:*
* all three phases report in **one** run, and checking continues after each error
  (recovery at `;`: `statement : error ';'`);
* the exit status is 1 because the **first** error is lexical;
* statements 1 and 2 have no `[stmt]` line because they never reached the semantic phase;
* statement 10 has no `;` and is reported at the end of the file (line 35).

---

## C. Extra features

### F1. Token table (`--tokens`)
```
$ echo "SELECT name FROM students WHERE cgpa >= 3.5;" | ./queryguard --tokens
LINE:COL  CATEGORY    TOKEN      LEXEME
1:1       KEYWORD     SELECT     SELECT
1:8       IDENTIFIER  IDENT      name
1:13      KEYWORD     FROM       FROM
1:18      IDENTIFIER  IDENT      students
1:27      KEYWORD     WHERE      WHERE
1:33      IDENTIFIER  IDENT      cgpa
1:38      OPERATOR    GE         >=
1:41      DECIMAL     DEC_LIT    3.5
1:44      DELIMITER   SEMICOLON  ;
(9 tokens)

[stmt 1] line 1: SELECT -> VALID
    table   : students
    columns : name TEXT
    where   : cgpa >= 3.5
    checked : 1 comparison, all types compatible

Summary: 1 statement (1 valid, 0 invalid), 0 errors, 0 warnings -> VALID
```
*Observe:* the token categories (5 of the 7 appear here), position of each token, `>=` as one token.
*Module:* `lexer.l: lexer_print_tokens()`.

### F2. Syntax tree showing precedence (`--ast`)
```
$ echo "SELECT * FROM students WHERE age > 1 OR age < 2 AND id = 3;" | ./queryguard --ast
AST of statement 1:
SELECT  (1:1)
+-- columns: *
+-- table: students  (1:15)
`-- where:
    `-- OR
        +-- COMPARE >  (1:34)
        |   +-- COLUMN age  (1:30)
        |   `-- INTEGER 1  (1:36)
        `-- AND
            +-- COMPARE <  (1:45)
            |   +-- COLUMN age  (1:41)
            |   `-- INTEGER 2  (1:47)
            `-- COMPARE =  (1:56)
                +-- COLUMN id  (1:53)
                `-- INTEGER 3  (1:58)

[stmt 1] line 1: SELECT -> VALID
    table   : students
    columns : * = id, name, age, cgpa, dept
    where   : (age > 1 OR (age < 2 AND id = 3))
    checked : 3 comparisons, all types compatible

Summary: 1 statement (1 valid, 0 invalid), 0 errors, 0 warnings -> VALID
```
*Observe:* AND is lower in the tree, so it binds tighter than OR (`%left OR`, `%left AND` in `parser.y`).

### F3. Syntax tree of an UPDATE
```
$ echo "UPDATE students SET cgpa = 3.9, dept = 'EEE' WHERE id = 7;" | ./queryguard --ast
AST of statement 1:
UPDATE  (1:1)
+-- table: students  (1:8)
+-- set:
|   +-- ASSIGN cgpa  (1:21)
|   |   `-- DECIMAL 3.9  (1:28)
|   `-- ASSIGN dept  (1:33)
|       `-- STRING 'EEE'  (1:40)
`-- where:
    `-- COMPARE =  (1:55)
        +-- COLUMN id  (1:52)
        `-- INTEGER 7  (1:57)

[stmt 1] line 1: UPDATE -> VALID
    table   : students
    set     : cgpa DECIMAL <- 3.9, dept TEXT <- 'EEE'
    where   : id = 7
    checked : 1 comparison, all types compatible

Summary: 1 statement (1 valid, 0 invalid), 0 errors, 0 warnings -> VALID
```

### F4. The schema (symbol table)
```
$ ./queryguard --schema
Predefined schema (read-only):
  students(id INTEGER, name TEXT, age INTEGER, cgpa DECIMAL, dept TEXT)
  courses(id INTEGER, title TEXT, credits INTEGER)
  enrollments(student_id INTEGER, course_id INTEGER, grade TEXT)
```

### F5. Help
```
$ ./queryguard --help
Usage: queryguard [options] [file.sql | -]
Validates a script of SQL statements (lexical, syntax, semantic checks).
Reads standard input when no file (or '-') is given.

Options:
  --tokens    print the token table before checking
  --ast       print the abstract syntax tree of each statement
  --schema    print the predefined schema and exit
  --version   print version and exit
  --help      print this help and exit

Exit status: 0 valid, 1 lexical error, 2 syntax error,
             3 semantic error, 4 usage/input error
```

### F6. Version
```
$ ./queryguard --version
QueryGuard 0.4.0-m4
```

### F7. Two lexical errors in the token table
```
$ echo "SELECT 12abc, \"x\" FROM students;" | ./queryguard --tokens
LINE:COL  CATEGORY    TOKEN      LEXEME
1:1       KEYWORD     SELECT     SELECT
1:8       ERROR       LEX_ERROR  12abc
1:13      DELIMITER   COMMA      ,
1:15      ERROR       LEX_ERROR  "x"
1:19      KEYWORD     FROM       FROM
1:24      IDENTIFIER  IDENT      students
1:32      DELIMITER   SEMICOLON  ;
(7 tokens)

error[LEXICAL] line 1, col 8: malformed number '12abc'
  hint: identifiers must start with a letter or '_'
error[LEXICAL] line 1, col 15: double-quoted text "x" is not supported
  hint: use single quotes for string literals, e.g. 'Rahim'

Summary: 1 statement (0 valid, 1 invalid), 2 errors, 0 warnings -> INVALID
```
Exit status **1**. *Observe:* both lexical errors in the same statement are reported (the lexer keeps
scanning), but the statement counts once.

### F8. Unsupported SQL is reported honestly
```
$ echo "SELECT name FROM students JOIN courses;" | ./queryguard
error[SYNTAX] line 1, col 27: unexpected identifier, expecting WHERE or ';'
  hint: 'JOIN' is not part of QueryGuard's SQL subset (see README: supported SQL)

Summary: 1 statement (0 valid, 1 invalid), 1 error, 0 warnings -> INVALID
```
Exit status **2**.

### F9. Usage error
```
$ ./queryguard missing.sql
error[USAGE]: cannot open file 'missing.sql'
```
Exit status **4**.

---

## D. Which module handles what (summary for the teacher)

| Case | First error | Exit | Handled in |
|---|---|---|---|
| V1–V7 | none | 0 | `lexer.l` → `parser.y` → `semantic.c` + `schema.c` → report |
| I1 `&` | LEXICAL | 1 | `lexer.l` (rule `.`) |
| I2 missing `;` | SYNTAX | 2 | `parser.y` (`yyerror()`), `lexer.l` `<<EOF>>` |
| I3 missing table name | SYNTAX | 2 | `parser.y` (`select_stmt`) |
| I4 unknown table | SEMANTIC | 3 | `semantic.c: report_unknown_table()`, `schema.c` |
| I5 unknown column | SEMANTIC | 3 | `semantic.c: resolve_column()` |
| I6 type mismatch | SEMANTIC | 3 | `semantic.c: check_comparison()` |
| I7 INSERT value count | SEMANTIC | 3 | `semantic.c: check_insert()` |
| I8 INSERT value type | SEMANTIC | 3 | `semantic.c: check_value()` |
| I9/I10 no WHERE | warning | 0 | `semantic.c: semantic_check()` |
| I11 whole file | LEXICAL first | 1 | all phases + `diag.c` (first category) |
| F1/F7 `--tokens` | – | 0/1 | `lexer.l: lexer_print_tokens()` |
| F2/F3 `--ast` | – | 0 | `ast.c: stmt_print_tree()` |
| F4 `--schema` | – | 0 | `schema.c: schema_print()` |
| F9 missing file | USAGE | 4 | `main.c` |

---

## E. Troubleshooting

| Problem | Cause | Fix |
|---|---|---|
| `flex: command not found` / `bison: command not found` / `gcc: command not found` | toolchain not installed in this Linux | `sudo apt-get install -y build-essential flex bison` (needs the Ubuntu password; do it before the lab) |
| `make: *** No targets specified and no makefile found` | wrong folder | `cd` to the folder that contains `Makefile` (`ls` must show `Makefile src tests`) |
| `bash: ./queryguard: No such file or directory` | not built yet, or `make clean` was run | `make` |
| Build prints `conflicts` and stops | the grammar was edited and has a conflict (`%expect 0`) | undo the edit (`git checkout -- src/parser.y`) and `make` |
| `make: warning: Clock skew detected` | file times on the Windows disk | harmless; run `make clean && make` once |
| Quotes go wrong, `>` creates a file, odd errors | the command was typed in **PowerShell** | open the Ubuntu terminal (`wsl -d Ubuntu`) and type it there |
| `$'\r': command not found` when running a script | the file has Windows line endings | the repo forces LF (`.gitattributes`); get a fresh copy with `git clone` |
| `echo $?` shows 0 after an error | another command ran in between | run `echo $?` directly after the queryguard command |
| Bangla text shows as `?` | the terminal font or encoding | the result does not change; use an ASCII example instead |
| `make test` reports a FAIL | the source was changed | `git status` / `git diff` to see what changed; `git checkout -- <file>` restores it |
| Nothing works and time is short | — | `git clone https://github.com/Raj2003-bubt/QueryGuard.git && cd QueryGuard && make && make test` |
