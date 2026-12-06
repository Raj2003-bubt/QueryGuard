# QueryGuard — Viva Questions and Answers

Sixty questions (20 basic, 25 intermediate, 15 advanced) and 15 strict follow-up questions. The answers
are short enough to say aloud, and every fact about QueryGuard is checked against the source and real
runs. File references point to where you can show the answer.

---

## Part A — Basic (20)

**1. What is a compiler?**
A program that translates source code in one language into another form (usually machine code). It does
this in phases: analysis (lexical, syntax, semantic) and synthesis (intermediate code, optimisation, code
generation).

**2. Which compiler phases does QueryGuard implement?**
The analysis phases, i.e. the *front end*: lexical analysis (Flex), syntax analysis (Bison) and semantic
analysis (C). It builds an AST as the intermediate representation. It does not generate or execute code.

**3. What does QueryGuard do, in one sentence?**
It checks a script of SQL statements (SELECT, INSERT, UPDATE, DELETE) against a predefined schema and
reports, for each statement, either a description (valid) or located error messages (invalid).

**4. If it does not produce machine code, why is it a compiler project?**
The project is about the front end, which is the part that decides whether a program is correct and what
it means. Validation, AST building and type checking are exactly what a compiler front end does.

**5. What is lexical analysis?**
Reading the input characters and grouping them into tokens, while skipping whitespace and comments.

**6. Token, lexeme and pattern: what is the difference?**
The lexeme is the actual text (`cgpa`). The token is its kind (`IDENT`). The pattern is the regular
expression that describes all lexemes of that token (`{ALPHA}{ALNUM}*`).

**7. Which token categories does QueryGuard have?**
Seven: KEYWORD, IDENTIFIER, INTEGER, DECIMAL, STRING, OPERATOR, DELIMITER (`lexer_token_category()` in
`lexer.l`). The guideline requires at least five.

**8. What is Flex?**
A scanner generator. From regular expressions with C actions (`lexer.l`) it generates a C function
`yylex()` that returns one token per call (`build/lex.yy.c`).

**9. What is Bison?**
A parser generator. From a context-free grammar with C actions (`parser.y`) it generates an LALR(1)
parser `yyparse()` (`build/parser.tab.c`).

**10. What is a context-free grammar?**
A set of productions of the form `non-terminal → sequence of symbols`, with a start symbol. It defines
which token sequences are valid programs.

**11. Terminal vs non-terminal?**
Terminals are tokens from the lexer (`SELECT`, `IDENT`, `';'`) and cannot be expanded. Non-terminals are
structures (`select_stmt`, `condition`) defined by productions.

**12. How many productions does your grammar have? Are they meaningful?**
43 productions over 20 non-terminals. Each describes real SQL structure: statements, column lists, value
lists, assignments, conditions with AND/OR/NOT, comparisons and literals.

**13. What is an AST?**
An abstract syntax tree: a tree of the essential structure of the input, without punctuation like `;` or
`(`. In QueryGuard it is a set of C structs (`Stmt`, `Expr`, lists) in `ast.h`.

**14. What is semantic analysis?**
Checking the *meaning* of syntactically correct input. Here that means names exist in the schema,
types are compatible, the INSERT value count matches, and no column is assigned twice.

**15. What is a symbol table and what plays that role here?**
A table that records the declared names and their attributes (such as types) and is used to resolve
every use of a name. In QueryGuard it is the predefined schema in `schema.c`: tables, columns and types.

**16. Which SQL statements are supported?**
`SELECT * | columns FROM table [WHERE …]`, `INSERT INTO table [(columns)] VALUES (…)`,
`UPDATE table SET col = literal, … [WHERE …]`, `DELETE FROM table [WHERE …]`. Conditions use
`= <> != < > <= >=`, AND, OR, NOT and parentheses.

**17. Which data types are there?**
Column types INTEGER, DECIMAL and TEXT. Literals: integer (`20`, `-5`), decimal (`3.75`) and string
(`'CSE'`).

**18. How do you build and run it?**
In WSL Ubuntu: `make` (Bison, then Flex, then GCC), then `./queryguard file.sql` or
`echo "…;" | ./queryguard`. `make test` runs the regression tests.

**19. What are the exit codes?**
0 valid, 1 lexical error, 2 syntax error, 3 semantic error, 4 usage/input error. The category of the
**first** error decides.

**20. What happens with an invalid character such as `&`?**
The lexer reports it with its position, e.g. `error[LEXICAL] line 1, col 42: invalid character '&'`
for demo case I1. The statement is invalid and the exit status is 1.

---

## Part B — Intermediate (25)

**21. What are the three sections of a Flex file?**
Definitions (options, C code in `%{ %}`, named patterns like `DIGIT`), rules (pattern + action), and user
code (C functions such as `lexer_begin()` and `lexer_print_tokens()`), separated by `%%`.

**22. How does Flex choose between two matching patterns?**
Longest match first; if the lengths are equal, the rule written first wins.

**23. Why are the keyword rules written before the identifier rule? Why is `selected` an identifier?**
`SELECT` matches both rules with the same length, so the earlier keyword rule wins. `selected` matches the
identifier rule with 8 characters but the keyword rule with only 6, so the longest match makes it an identifier.

**24. How are keywords and names case-insensitive?**
`%option caseless` makes every Flex pattern ignore case. Table and column names are compared with
`names_equal()` in `schema.c`, which compares lower-cased ASCII.

**25. How is the line and column of each token computed?**
`#define YY_USER_ACTION update_location(yytext, (int)yyleng);` runs before every rule. It stores the
current position in `yylloc` and then advances the counters over the lexeme (a newline increments the line
and resets the column).

**26. How do the lexer and the parser communicate?**
`yylex()` returns the token code; `yylval.str` carries the text of identifiers and literals; `yylloc`
carries the position. The parser calls `yylex()` whenever it needs the next token.

**27. What is `%union`?**
It declares the possible types of semantic values (`char *str`, `Expr *expr`, `Stmt *stmt`, …).
`%token <str> IDENT` and `%type <expr> condition` say which member each symbol uses.

**28. Why does Bison run before Flex in the Makefile?**
Bison generates `parser.tab.h` with the token codes, and the Flex scanner includes that header to return
those codes.

**29. Why is `12abc` a lexical error and not a syntax error?**
A dedicated pattern `-?{DIGIT}+("."{DIGIT}+)?{ALPHA}{ALNUM}*` matches it as one malformed number, which is
longer than the plain integer `12`. This gives a clear message at the right place:
`malformed number '12abc'`.

**30. How are quotes inside strings handled?**
Two single quotes inside a string stand for one quote: `'O''Brien'` is one STRING token. A string may not
span lines; an unterminated string is a lexical error.

**31. What is LALR(1) parsing?**
Bottom-up shift-reduce parsing with 1 token of lookahead, using LR(0) item sets merged by core with
lookahead sets. Bison builds 78 states for our grammar (`build/parser.output`).

**32. What are shift and reduce?**
Shift pushes the next token onto the stack. Reduce replaces the right-hand side of a production on top of
the stack by its left-hand non-terminal and runs the rule's C action.

**33. What is a shift/reduce conflict, and how did you avoid them?**
A state where the parser could either shift or reduce on the same lookahead. Our condition grammar
(`condition AND condition`, `condition OR condition`) would have them. `%left OR`, `%left AND` and
`%precedence NOT` resolve them, and `%expect 0` makes the build fail if any appear.

**34. What is the precedence of AND, OR and NOT? Give an example.**
NOT > AND > OR, and AND/OR are left-associative. `age > 1 OR age < 2 AND id = 3` is parsed as
`age > 1 OR (age < 2 AND id = 3)`; `--ast` shows AND under OR.

**35. Why are list rules left-recursive (`column_list : column_list ',' IDENT`)?**
With an LR parser, left recursion reduces after every element, so the stack stays small for any length.
Right recursion would push the whole list first.

**36. What does `statement : error ';'` do?**
It is the error-recovery rule. After a syntax error Bison pops back to a state where `error` can be
shifted, discards tokens up to the next `;`, reduces this rule and continues with the next statement.

**37. What is `%destructor` for?**
During error recovery Bison throws away values on the stack (strings, half-built trees). `%destructor`
tells it how to free each type, so bad input does not leak memory.

**38. What do `parse.error verbose` and `parse.lac full` do?**
Verbose errors say what was found and what was expected ("unexpected WHERE, expecting identifier"). LAC
(lookahead correction) makes that expected list exact. Without it, LALR default reductions can hide valid
tokens (for example WHERE after a table name).

**39. Why is `UPDATE students SET cgpa = age;` a syntax error and not a semantic error?**
The grammar only allows a literal after `=` in SET (`assignment : IDENT '=' literal`). An identifier there
does not fit any rule, so the parser reports it.

**40. Where is the AST built? Give an example.**
In the grammar actions. Example: `comparison : operand comp_op operand { $$ = expr_compare((CompareOp)$2, $1, $3, LOC(@2)); }`.
The constructors are in `ast.c`.

**41. When does semantic analysis run?**
Once per statement, *during* parsing: when Bison reduces `statement : sql_stmt ';'`, the action calls
`driver_handle_statement()` (`main.c`). That function runs `semantic_check()`, prints the result and frees the AST.

**42. How is an unknown table detected, and why are its columns not reported?**
`schema_find_table()` returns NULL and `report_unknown_table()` prints the error and a hint.
`semantic_check()` then returns immediately (the cascade rule), because every column of an unknown table
would be "unknown" too, and those messages would only be noise.

**43. `age = 20.0` is valid, but `INSERT INTO students (id) VALUES (3.5)` is not. Why?**
Comparisons only need compatible kinds: numbers with numbers (`types_compatible()`). Storing is stricter
(`value_fits()`): an INTEGER column accepts only integer literals, because 3.5 would lose its fraction.

**44. How is an INSERT validated?**
`check_insert()`: every listed column must exist and appear once. Then the number of values must equal
the number of target columns (the listed ones, or all columns when there is no list); if not, only this
error is reported. Otherwise each value is paired by position with its column and checked with `check_value()`.

**45. How does "did you mean" work?**
`schema_suggest_table()` / `schema_suggest_column()` compute the Levenshtein edit distance to every
defined name and suggest the closest one, only if the distance is at most 2 and smaller than the typed
name's length (`gpa` → `cgpa`).

---

## Part C — Advanced (15)

**46. Why an AST and a separate semantic pass instead of checking inside the grammar actions?**
It separates the phases (short grammar actions, all meaning checks in one file), allows checks that need
the whole statement (INSERT columns vs values), and lets the analyzer choose the order (table before
columns). The tree also records precedence and positions for messages and for `--ast`.

**47. How is memory managed? Can bad input leak?**
The lexer `strdup`s lexemes (`copy_lexeme()`). Ownership moves into AST nodes (`xcalloc()`). Each
statement is freed by `stmt_free()` right after it is checked. Values discarded during error recovery are
freed by `%destructor`. Flex state is freed by `lexer_end()`. All tests pass under LeakSanitizer with no
report. Running out of memory ends the program with exit code 4.

**48. What would happen without `if (yychar == LEX_ERROR) return;` in `yyerror()`?**
Every lexical error would be followed by a second, misleading syntax error on the `LEX_ERROR` token. The
check keeps one message per mistake.

**49. How does recovery after an unterminated string work?**
The pattern `'([^'\n]|'')*` takes the rest of the line. If that text contains a `;`, `yyless(keep)` gives
everything from the `;` back to the scanner and the column counter is corrected. The parser then sees the
`;` and can recover and check the next statements.

**50. Why does the exit status reflect the first error and not the most serious one?**
It is deterministic and simple to test: the first problem in the file decides. A script can contain all
three kinds of error; `diag.c` keeps `first_error` and `main()` returns it.

**51. How do you know the grammar has no conflicts?**
`%expect 0` makes Bison fail the build on any conflict. `build/parser.output` has no conflict lines, and
`verify.sh` counts them (0). Removing the precedence lines produces 6 shift/reduce conflicts in 3 states,
which shows that the declarations are what resolves them.

**52. What is the difference between LALR(1) and canonical LR(1)?**
LR(1) keeps separate states for every lookahead context. LALR(1) merges states with the same LR(0) core,
which gives far fewer states. The merge can create reduce/reduce conflicts that LR(1) would not have;
Bison reports them, and our grammar has none.

**53. How is the program protected against unusual input?**
Input is limited to 1 MiB, identifiers to 63 characters, strings to 255 characters, and each limit is
reported as an error. Fixed-size buffers are written with size checks (`snprintf`, `strncat` with the
remaining size, a length check before `strcat` in the tree printer).
Robustness runs fed 27,564 generated inputs under ASan + UBSan + LSan with no crash, hang or report
(M4 re-run, `TEST_REPORT.md` M4 addendum and §12). Caveat: 16,882 of those inputs contained no SQL statement and ended with exit 4,
so they only show that the program does not crash.

**54. How did you test it?**
157 regression tests. Each test file states its expected exit code, first error category, error/warning
counts, exact position of the first error and text the output must contain (`tests/run_tests.sh`). There
are also 31 command-line tests (options, limits, stdin, CRLF, 2100 statements). `scripts/runner_selfcheck.sh`
proves the runner catches wrong expectations, and `docs/TEST_MATRIX.md` lists every test with its expected
and actual result.

**55. What are sanitizers, and what did they find?**
Compiler instrumentation that checks at run time. ASan finds invalid memory access, UBSan finds undefined
behaviour (e.g. overflow), and LSan finds leaks. All tests pass under them with no report. Small "canary"
programs with deliberate bugs proved that each sanitizer was really active (M3, and again in M4).

**56. What is code coverage and what are your figures?**
The share of source lines (and branches) executed by the tests, measured with gcov. Line coverage of the
seven source files is 89.44 % (`lexer.l`) to 100 % (`parser.y`), and `semantic.c` is 98.55 %
(`TEST_REPORT.md` §13; the M4 re-measurement gave the same line figures, `docs/evidence/m4_coverage.log`). Coverage shows what ran, not that it is
correct. The lines that never run are mainly defensive code: out-of-memory handlers, `default:`
fallbacks, and token names that the `--tokens` tests never print.

**57. How would you add `LIMIT n` to SELECT?**
Lexer: a `LIMIT` keyword rule (and its category/name). Parser: `%token LIMIT`, an `opt_limit` non-terminal
(`%empty | LIMIT INT_LIT`) at the end of `select_stmt`. AST: a field in `Stmt`. Semantic: the value must
not be negative. Tests: valid and invalid cases. The conflict check would show any grammar problem.

**58. What are the main limitations?**
A fixed schema (no CREATE TABLE); no JOIN, ORDER BY, GROUP BY, NULL, LIKE, IN, BETWEEN, functions,
arithmetic or sub-queries; no constraints (keys, NOT NULL); after a syntax error the rest of that statement
is skipped; columns count bytes, so non-ASCII text inside strings shifts columns; no execution.

**59. Syntax error vs semantic error: give one example of each from QueryGuard.**
Syntax: `SELECT name FROM WHERE age > 20;` (the table name is missing; the form is wrong). Semantic:
`SELECT name FROM students WHERE dept = 3;` (the form is correct, but TEXT is compared with a number).

**60. What would you improve next?**
Report more than one syntax error per statement (finer recovery points), support ORDER BY/LIMIT,
load the schema from a file, count columns in characters instead of bytes, and add constraints such as
NOT NULL.

---

## Part D — Strict follow-up questions (15)

**F1. "Show me exactly where a keyword becomes a token."**
`src/lexer.l`, the rules `SELECT { return SELECT; }` …, which are listed before the identifier rule. The
code `SELECT` is defined by `%token SELECT "SELECT"` in `parser.y`.

**F2. "What is in `yylval` when the token is SELECT?"**
Nothing meaningful. Only identifiers and literals set `yylval.str`; keywords, operators and delimiters
carry no value.

**F3. "Who frees the string the lexer `strdup`s?"**
The AST node that receives it, via `stmt_free()` after the statement is checked. If it is discarded
during error recovery, the `%destructor { free($$); } <str>` frees it. In `--tokens` mode,
`lexer_print_tokens()` frees it right away.

**F4. "What does `SELECT * FROM students WHERE age > 1 < 5;` give?"**
A syntax error: `unexpected '<', expecting AND or OR or ';'`, exit status 2. A comparison is exactly
`operand comp_op operand`; chains are not in the grammar.

**F5. "Delete `%left AND` and build. What happens?"**
Bison reports shift/reduce conflicts, and because of `%expect 0` the build fails. Without the AND
precedence the parser cannot decide between `(a AND b) OR c` and `a AND (b OR c)`.

**F6. "Is `'O''Brien'` one token or three?"**
One STRING token. The pattern `'([^'\n]|'')*'` accepts `''` inside the quotes.

**F7. "Why does `-5` work but `- 5` fail?"**
The number patterns start with an optional `-` directly before the digits. A lone `-` matches only the
catch-all rule, so it is `invalid character '-'`. QueryGuard has no arithmetic, so a lone minus means nothing.

**F8. "Two mistakes in one statement: how many messages?"**
It depends on the phase. All lexical errors are reported, because the lexer keeps scanning (e.g. `12abc`
and `"x"` in one statement). For syntax, only the first is reported: the rest of the statement is skipped
up to `;`. All semantic errors are reported, because every comparison and value is checked. Errors in
different statements are always reported.

**F9. "Why is `DELETE FROM enrollments;` not an error?"**
It is legal SQL. QueryGuard warns (`DELETE without WHERE affects every row …`) but the statement is
valid and the exit status is 0. Rejecting legal SQL would be wrong.

**F10. "Your guideline needs three features beyond printing tokens. Which are they?"**
Syntax validation with exact messages; error recovery across statements; name resolution against the
schema with suggestions; type checking of comparisons; AST construction and display (`--ast`); a report
for valid statements; warnings; INSERT/UPDATE/DELETE checks; value-to-column checks. That is nine beyond
the token table (F2–F10 in `COMPLIANCE.md`).

**F11. "What is the time complexity?"**
Lexing and LALR parsing are linear in the input length. Schema look-ups are linear in the number of tables
and columns (3 tables, at most 5 columns). The duplicate-column checks are quadratic in the list length,
which is tiny.

**F12. "Can `SELECT name;` (no FROM) be valid?"**
No. `select_stmt` requires `FROM IDENT`, so this is a syntax error, `unexpected ';', expecting FROM or ','`.

**F13. "Did you write this yourselves? Explain any part I point at."**
Answer honestly how the project was developed, including any AI assistance, in the way the instructor's
policy requires. Then show understanding by explaining and changing the code (the exercises in
`EXERCISES.md` and `PRACTICE_EXERCISES.md` are practice for this).

**F14. "What happens on an empty file or a file with only comments?"**
No statement is found. QueryGuard reports `error[USAGE]: no SQL statements found in '<file>'` and exits
with 4.

**F15. "How do you know your test expectations are not just copied from the program's output?"**
The expectations were computed by hand from the input (line/column, category, counts) before running.
The runner checks every one of them. `runner_selfcheck.sh` plants four wrong expectations and confirms
that exactly those four fail.
