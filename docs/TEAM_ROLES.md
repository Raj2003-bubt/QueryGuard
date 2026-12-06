# QueryGuard — Three-Member Team Preparation

**Important.**
* This document proposes how three members can **divide the presentation and the preparation**. It does
  not record who wrote which code, and it does not claim any individual contribution.
* Member 1, Member 2 and Member 3 are placeholders. Write in your real names, and record your real
  contributions truthfully in the table in §6.
* The guideline (PDF §4) says: "All three members must participate in design, coding, testing, and
  demonstration" and every member "must be prepared to explain tokens, grammar rules, code integration,
  and the project's functionality". So **everyone must understand the whole pipeline**, not only their
  own part.
* Confirm with your instructor what the course allows regarding AI assistance, and disclose it as
  required.

---

## 1. Primary responsibilities

| | Member 1 | Member 2 | Member 3 |
|---|---|---|---|
| Phase | Lexical analysis | Syntax analysis + AST | Semantic analysis, diagnostics, testing |
| Files | `src/lexer.l`, `src/frontend.h`, `Makefile` (build order) | `src/parser.y`, `src/ast.h`, `src/ast.c` | `src/schema.[ch]`, `src/semantic.[ch]`, `src/diag.[ch]`, `src/main.c`, `tests/` |
| Explains | tokens, lexemes, regular expressions, longest match, keywords vs identifiers, literals, line/column, lexical errors, `--tokens` | CFG, the 43 productions, LALR(1), shift/reduce, precedence, conflicts, error recovery, AST nodes, `--ast` | symbol table (schema), name resolution, type rules, INSERT/UPDATE/DELETE checks, warnings, exit codes, tests, sanitizers, coverage |
| Study guide | [LEXER_GUIDE.md](LEXER_GUIDE.md) | [PARSER_GUIDE.md](PARSER_GUIDE.md) | [SEMANTIC_ANALYSIS_GUIDE.md](SEMANTIC_ANALYSIS_GUIDE.md), [TEST_REPORT.md](TEST_REPORT.md) |
| Demo part | Parts 0–2 of the standard demo | Part 3 | Parts 4–6 |

Shared by everyone: [ARCHITECTURE.md](ARCHITECTURE.md) (the whole pipeline), [DEMO_GUIDE.md](DEMO_GUIDE.md),
[VIVA_QUESTIONS.md](VIVA_QUESTIONS.md), [PRACTICE_EXERCISES.md](PRACTICE_EXERCISES.md).

---

## 2. Member 1 — Flex and lexical analysis

### Speaking section (about 2 minutes)
> "The lexer is written in Flex, in `src/lexer.l`. It reads the SQL characters and groups them into
> tokens. We have seven token categories: keywords, identifiers, integers, decimals, strings, operators and
> delimiters. Each rule is a regular expression with a C action. Flex always takes the longest match, and
> on a tie the rule written first wins. That is why the keyword rules come before the identifier rule,
> and why `selected` is still an identifier. `%option caseless` makes keywords case-insensitive. Before every
> rule, `YY_USER_ACTION` calls `update_location()`, so every token knows its line and column. For an
> identifier or literal we copy the text into `yylval.str` for the parser. Invalid input, such as `&`,
> `12abc`, double-quoted text or an unterminated string, is reported as a lexical error. The lexer then
> returns a special token `LEX_ERROR`, which makes the parser skip to the next semicolon without a second
> message."

### Practical code explanation (show on screen)
1. `lexer.l` lines 19–21: the options.
2. Lines 80–91: keyword rules. Lines 94–101: the three number rules (malformed, decimal, integer).
3. Lines 104–113: the identifier rule with the 63-character limit.
4. Lines 116–149: string rules (`''` escape, unterminated + `yyless`, double quotes).
5. Lines 37–55: `update_location()` and `YY_USER_ACTION`.
6. `lexer_token_category()`: how the 7 categories are assigned.

### Individual demonstration task
```bash
echo "SELECT name FROM students WHERE cgpa >= 3.5;" | ./queryguard --tokens
echo "SELECT name FROM students WHERE age > 20 & cgpa > 3.0;" | ./queryguard ; echo $?
echo "SELECT 12abc, \"x\" FROM students;" | ./queryguard --tokens
```
Then, without help, predict the tokens of `UPDATE students SET dept = 'EEE' WHERE id != -5;` and check
them with `--tokens`.

### Cross-questions to prepare
* Why is `12abc` a lexical error but `12 abc` a syntax error?
* What is the difference between `-5` and `- 5` in QueryGuard?
* How does the parser get the text of an identifier? Who frees that memory?
* What happens if a string has no closing quote and contains a `;`?
* Why is `<=` one token and not `<` followed by `=`?
* Why must Bison run before Flex in the Makefile?

---

## 3. Member 2 — Bison grammar, parser, AST

### Speaking section (about 2 minutes)
> "The parser is written in Bison, in `src/parser.y`. It is an LALR(1) parser: it reads one token of
> lookahead and decides to shift or reduce using tables that Bison generates. Our grammar has 43
> productions over 20 non-terminals. A script is a list of statements, each ending with a semicolon:
> SELECT, INSERT, UPDATE or DELETE. WHERE conditions use AND, OR, NOT and parentheses. The condition
> grammar is ambiguous, so we declare precedence with `%left OR`, `%left AND` and `%precedence NOT`.
> With `%expect 0` the build fails on any conflict, and we have zero. Every rule has a C action that builds
> part of the abstract syntax tree, for example `expr_compare()`. When a statement is complete, the action
> hands it to the semantic analyzer. If a statement has a syntax error, `yyerror()` reports exactly what was
> expected, and the rule `statement : error ';'` skips to the next semicolon, so every statement is still
> checked."

### Practical code explanation (show on screen)
1. `parser.y` `%union`, `%token`, `%type` (lines 52–82).
2. Precedence lines 85–87; `%expect 0` line 50; `%destructor` lines 90–95.
3. The grammar (lines 101–229): `statement`, `select_stmt`, `insert_stmt`, `condition`, `comparison`.
4. One action: `comparison : operand comp_op operand { $$ = expr_compare(...); }`, then the
   constructor in `ast.c`.
5. `yyerror()` and `is_unsupported_word()` at the end of `parser.y`.
6. `ast.h`: `Expr` and `Stmt`.

### Individual demonstration task
```bash
echo "SELECT * FROM students WHERE age > 1 OR age < 2 AND id = 3;" | ./queryguard --ast
echo "SELECT name FROM WHERE age > 20;" | ./queryguard
printf "SELECT name FROM students;\nSELECT title FORM courses;\nDELETE FROM enrollments WHERE grade = 'F';\n" | ./queryguard
grep -c "^State " build/parser.output
```
Then draw the tree of `WHERE NOT a = 1 OR b = 2 AND c = 3` on paper and compare it with `--ast`.

### Cross-questions to prepare
* What is a shift/reduce conflict? Give one from this grammar and how it is resolved.
* What happens if you delete `%left AND`? (Exercise B in [EXERCISES.md](EXERCISES.md).)
* Why are the list rules left-recursive?
* After `INSERT INTO students`, how does the parser decide whether a column list follows?
* Why is `UPDATE students SET cgpa = age;` a syntax error?
* What does `%destructor` prevent?
* What does LAC (`parse.lac full`) change in the messages?

---

## 4. Member 3 — Schema, semantic analysis, diagnostics, testing

### Speaking section (about 2 minutes)
> "After a statement is parsed, the C semantic analyzer in `src/semantic.c` checks its meaning. The
> predefined schema in `src/schema.c` is our symbol table: three tables with INTEGER, DECIMAL and TEXT
> columns. `semantic_check()` first looks the table up. If it does not exist we report only that,
> because its columns cannot be checked. Then it resolves every column, checks that both sides of each
> comparison have compatible types, and for INSERT and UPDATE that every value fits its column and that the
> number of values matches. Misspelled names get a 'did you mean' suggestion based on edit distance. All
> messages go through `diag.c` in one format with category, line and column. The category of the first
> error is the exit status. We have 157 automated tests that check the exit code, category, exact
> position and message text. They also pass under AddressSanitizer, UBSan and LeakSanitizer."

### Practical code explanation (show on screen)
1. `schema.c`: the `tables[]` array, `schema_find_table()`, `names_equal()`.
2. `semantic.c: semantic_check()` (explain each step, see SEMANTIC_ANALYSIS_GUIDE §5).
3. `check_comparison()` + `types_compatible()` against `check_value()` + `value_fits()`.
4. `check_insert()`: count first, then pairing and types.
5. `diag.c: diag_error()` (first category) and `main.c`: `return (int)diag_first_category();`.
6. One test file header, e.g. `tests/invalid/m2_s03_insert_too_few_values.sql`, and `tests/run_tests.sh`.

### Individual demonstration task
```bash
./queryguard --schema
echo "SELECT name, gpa FROM students;" | ./queryguard
echo "INSERT INTO courses VALUES (5, 'Compilers');" | ./queryguard
./queryguard examples/demo_invalid.sql ; echo $?
make test
```
Then predict the result of `INSERT INTO students (age, name) VALUES ('Rahim', 20);` (number of errors,
exit status) before running it.

### Cross-questions to prepare
* Why is the schema called a symbol table?
* Why is `age = 20.0` valid, while storing `3.5` into an INTEGER column is an error?
* Why does `SELECT x FROM nowhere;` report only the table?
* Why is DELETE without WHERE only a warning?
* How does the test runner decide PASS/FAIL? How do you know the runner itself works? (`scripts/runner_selfcheck.sh`)
* What do the sanitizers check, and how do you know they were active? (canary programs, `TEST_REPORT.md`)

---

## 5. How the three modules integrate (everyone must be able to explain this)

```
Member 1                    Member 2                                Member 3
lexer.l ---- tokens ----->  parser.y ---- Stmt * (AST) ---------->  semantic.c + schema.c
 yylex()      yylval.str     yyparse()     driver_handle_statement()  semantic_check()
              yylloc         grammar actions -> ast.c                 semantic_print_summary()
    |                            |                                        |
    +------ diag_error(LEXICAL) -+---- diag_error(SYNTAX) ----------------+-- diag_error(SEMANTIC)
                                         diag.c: first category = exit status   (main.c)
```
Check yourselves with the "one query, all phases" exercise. Each member traces
`SELECT name FROM students WHERE dept = 3;` through the **whole** pipeline:
1. Tokens (Member 1's part): `SELECT` `IDENT(name)` `FROM` `IDENT(students)` `WHERE` `IDENT(dept)` `'='` `INT_LIT(3)` `';'`.
2. Grammar (Member 2's part): `select_stmt` with `opt_where : WHERE condition`, `condition : comparison`;
   AST `COMPARE =` with `COLUMN dept` and `INTEGER 3`.
3. Semantics (Member 3's part): table found; `dept` is TEXT; INTEGER vs TEXT is incompatible →
   `error[SEMANTIC] line 1, col 38: type mismatch: …`, exit status 3.

Interfaces to know: `frontend.h` (between `main.c` and the generated code), `%union`/`yylval` (lexer →
parser), `Stmt` in `ast.h` (parser → semantic), `DiagCategory` in `diag.h` (all phases → exit status).

### Swap drill (the night before)
Each member gives the other two members' speaking sections once, from memory, and the others ask the
cross-questions. A teacher may ask any member about any phase.

---

## 6. Contribution record (fill in truthfully; do not leave invented entries)

| Member (real name) | Design | Coding | Testing | Demonstration | Notes / evidence (commits, files) |
|---|---|---|---|---|---|
| Member 1: | | | | | |
| Member 2: | | | | | |
| Member 3: | | | | | |

AI assistance used (as required by the instructor's policy): ______________________________
