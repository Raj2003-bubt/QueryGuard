# QueryGuard — Demonstration Script

Three versions: a **3-minute** demo, a **standard 8–10-minute** demo and a **complete technical**
demonstration. Case names (V1, I4, F2, …) refer to [DEMO_GUIDE.md](DEMO_GUIDE.md), which shows the
exact output of each command. Member 1, Member 2 and Member 3 are placeholders: write in your own
names and the parts you actually worked on.

Preparation (before the teacher arrives) is in DEMO_GUIDE.md, section 0. Before you start:
`make` finished with no warnings, `make test` shows 157/157, `bash scripts/demo_check.sh m4` shows
27/27, and the terminal is in the project folder with a large font.

Tip: copy the commands from this file. They are written for the **Ubuntu (WSL) terminal**.

---

## 1. The 3-minute demo

| Time | Who | Do | Say (short) |
|---|---|---|---|
| 0:00–0:20 | Member 1 | – | "QueryGuard is a compiler front end for a small SQL subset. Flex does the lexical analysis, Bison the syntax analysis, and C the semantic checks against a predefined schema. It validates SQL; it does not run it." |
| 0:20–0:45 | Member 1 | `make clean && make` | "Bison generates the parser, Flex the scanner, GCC compiles everything: no warnings, and `%expect 0` guarantees no grammar conflicts." |
| 0:45–1:15 | Member 2 | V3: `echo "SELECT name, dept FROM students WHERE cgpa >= 3.5 AND dept = 'CSE';" \| ./queryguard` | "A valid query: the report shows the table, the typed columns and the condition as the parser understood it. Both comparisons were type-checked." |
| 1:15–2:15 | Member 3 | `./queryguard examples/demo_invalid.sql` then `echo $?` | "One file with a lexical, a syntax and five semantic errors, plus two warnings. Every message has a category, line and column, and a hint. QueryGuard recovers at each semicolon, so it checks every statement. The exit status 1 is the category of the first error." |
| 2:15–2:45 | Member 2 | F2: `echo "SELECT * FROM students WHERE age > 1 OR age < 2 AND id = 3;" \| ./queryguard --ast` | "The syntax tree shows operator precedence: AND binds tighter than OR, which we declared with `%left` in Bison." |
| 2:45–3:00 | Member 3 | `make test` | "157 automated tests pass, and the same tests pass under AddressSanitizer and LeakSanitizer." |

(In the table, `\|` is the pipe character `|`.)

---

## 2. The standard demo (8–10 minutes)

### Part 0 — Introduction (Member 1, ~45 s)
```bash
./queryguard --schema
```
Say: "Our input language is a subset of SQL: SELECT, INSERT, UPDATE and DELETE with WHERE conditions.
The schema is our symbol table. It has three tables with INTEGER, DECIMAL and TEXT columns. The compiler
has three phases: Flex turns characters into tokens, Bison checks the grammar and builds a syntax tree,
and our C code checks the meaning against the schema."

Point at the pipeline diagram in [ARCHITECTURE.md](ARCHITECTURE.md) §1 if a screen is available.

### Part 1 — Build (Member 1, ~45 s)
```bash
make clean && make
```
Say: "Bison runs first: it creates `parser.tab.c` and the token header. Flex then creates `lex.yy.c`, using
the token codes from that header. GCC compiles with `-Wall -Wextra -Wpedantic`, and there are no warnings."

### Part 2 — Lexical analysis (Member 1, ~1.5 min)
```bash
echo "SELECT name FROM students WHERE cgpa >= 3.5;" | ./queryguard --tokens        # F1
echo "SELECT name FROM students WHERE age > 20 & cgpa > 3.0;" | ./queryguard       # I1
echo $?
echo "SELECT 12abc, \"x\" FROM students;" | ./queryguard --tokens                   # F7
```
Say:
* "Each token has a category, a token name, the lexeme and its line:column. We have 7 categories."
* "`>=` is one token because Flex always takes the longest match."
* "`&` is not part of our language: a lexical error, exit status 1."
* "`12abc` is a malformed number, not 12 followed by abc. We have a special rule for it, and double
  quotes get their own message. Both errors are found in one pass."

### Part 3 — Syntax analysis (Member 2, ~2 min)
```bash
echo "SELECT * FROM students" | ./queryguard                                         # I2
echo "SELECT name FROM WHERE age > 20;" | ./queryguard                               # I3
echo "SELECT * FROM students WHERE age > 1 OR age < 2 AND id = 3;" | ./queryguard --ast   # F2
echo "SELECT name FROM students JOIN courses;" | ./queryguard                        # F8
```
Say:
* "When a token does not fit the grammar, Bison reports what it found and what it expected, because we
  use verbose errors with lookahead correction."
* "The `--ast` tree shows the structure the parser built. AND is below OR, so it binds tighter."
* "JOIN is outside our subset. We say so honestly instead of giving a confusing error."

### Part 4 — Semantic analysis (Member 3, ~2.5 min)
```bash
cat examples/demo_valid.sql
./queryguard examples/demo_valid.sql                                                 # V7
echo "SELECT * FROM student;" | ./queryguard                                         # I4
echo "SELECT name, gpa FROM students;" | ./queryguard                                # I5
echo "SELECT name FROM students WHERE dept = 3;" | ./queryguard                      # I6
echo "INSERT INTO courses VALUES (5, 'Compilers');" | ./queryguard                   # I7
echo "INSERT INTO students (id, name) VALUES ('7', 'Rahim');" | ./queryguard         # I8
echo "DELETE FROM enrollments;" | ./queryguard                                       # I10
```
Say:
* "All eight statements are valid: SELECT, INSERT, UPDATE and DELETE. For each one we print what was
  checked."
* "These statements are grammatically correct, but they mean something impossible: the table does not
  exist, the column does not exist, TEXT is compared with a number, the value count is wrong, a string
  goes into an INTEGER column. Only the semantic phase can find these, by looking names up in the schema."
* "We suggest the closest name using edit distance."
* "DELETE without WHERE is legal SQL, so it is a warning and the exit status stays 0."

### Part 5 — Everything together (Member 3 or Member 2, ~1 min)
```bash
./queryguard examples/demo_invalid.sql                                               # I11
echo $?
```
Say: "All three phases in one run. After each error the parser skips to the next semicolon. The exit
status is 1 because the first error is lexical."

### Part 6 — Testing (Member 3, ~1 min)
```bash
make test
make asan
```
Say: "157 regression tests check the exit code, the error category, the exact line and column, and
parts of the message. `make asan` runs them again under AddressSanitizer, UndefinedBehaviorSanitizer and
LeakSanitizer: no memory errors and no leaks. Coverage and robustness results are in `docs/TEST_REPORT.md`."

### Closing (any member, ~20 s)
"QueryGuard meets the guideline: Flex, Bison and C; 7 token categories; 43 grammar productions; ten
features beyond printing tokens; useful output for valid input and located messages for invalid input."

---

## 3. The complete technical demonstration (~20–25 minutes)

Use this if the teacher asks for details. It is the standard demo plus the following.

### 3.1 Code walkthrough (each member, 2–3 minutes)
* **Member 1 — `src/lexer.l`:** options (`caseless`), keyword rules before the identifier rule,
  number/identifier/string rules, `update_location()` + `YY_USER_ACTION`, `copy_lexeme()`, the `LEX_ERROR`
  token. Guide: [LEXER_GUIDE.md](LEXER_GUIDE.md).
* **Member 2 — `src/parser.y`:** `%union`, `%token`, `%type`, precedence lines, `%destructor`, the
  `statement : error ';'` rule, one action that builds a node (`comparison`), `yyerror()`.
  Guide: [PARSER_GUIDE.md](PARSER_GUIDE.md).
* **Member 3 — `src/semantic.c`, `src/schema.c`, `src/diag.c`:** `semantic_check()` line by line,
  `resolve_column()`, `check_comparison()` vs `check_value()`, `check_insert()`, the first-error exit
  code. Guide: [SEMANTIC_ANALYSIS_GUIDE.md](SEMANTIC_ANALYSIS_GUIDE.md).

### 3.2 Bison automaton and conflicts (Member 2)
```bash
grep -c "^State " build/parser.output        # 78
grep -i conflict build/parser.output          # no output = no conflicts
sed -n '/^Grammar/,/^Terminals/p' build/parser.output | head -40
```
Explain shift/reduce with the AND/OR example; mention that removing the precedence lines gives 6
conflicts (exercise B in [EXERCISES.md](EXERCISES.md)).

### 3.3 More AST views (Member 2)
```bash
echo "INSERT INTO students (id, name) VALUES (8, 'Karim');" | ./queryguard --ast
echo "SELECT name FROM students WHERE NOT (age > 20 AND dept = 'CSE');" | ./queryguard --ast
echo "UPDATE students SET cgpa = 3.9, dept = 'EEE' WHERE id = 7;" | ./queryguard --ast     # F3
```

### 3.4 Tests in detail (Member 3)
```bash
head -6 tests/invalid/m2_s03_insert_too_few_values.sql   # the expectation header of one test
bash scripts/verify.sh m4                                # clean build + warnings + conflicts + tests + sanitizers
bash scripts/demo_check.sh m4                            # every demo command, compared with recorded output
```
Show `docs/TEST_MATRIX.md` (every test with expected and actual result) and `docs/TEST_REPORT.md` §13
(gcov line and branch coverage). `make qa` takes about 15 minutes, so show its saved logs in
`docs/evidence/` instead of running it live.

### 3.5 Live change (optional, only if asked; do it on a copy or undo it with git)
Add a column to `students` in `src/schema.c`, run `make`, then `./queryguard --schema`. Restore with
`git checkout -- src/schema.c && make`.

---

## 4. If something goes wrong during the demo
* Build fails: run `make clean && make` and read the first error line. See DEMO_GUIDE.md §E.
* An output looks different from the guide: run `bash scripts/demo_check.sh m4`. It shows which case
  differs.
* No working terminal: show the recorded outputs in `docs/evidence/m4_demo.log` and `docs/evidence/m4_tests.log`
  and say clearly that they are saved results.
