# QueryGuard — Parser and Bison Walkthrough

File: `src/parser.y` (GNU Bison 3.8.2 turns it into `build/parser.tab.c` and `build/parser.tab.h`, and
writes the automaton to `build/parser.output`). Every grammar rule shown here is copied from
`parser.y`, and every output is real output of `./queryguard`.

---

## 1. Context-free grammar: the vocabulary

A **context-free grammar (CFG)** is a set of rules (productions) that describe which token sequences
form a correct program. Each rule has one non-terminal on the left and a sequence of symbols on the right:
```
delete_stmt : DELETE FROM IDENT opt_where ;
```
reads: "a `delete_stmt` is the keyword DELETE, then FROM, then an identifier, then an optional WHERE part".

| Term | Meaning | In QueryGuard |
|---|---|---|
| **Terminal** | A token from the lexer; it cannot be expanded further. | 28 declared tokens. 12 keywords: `SELECT FROM WHERE INSERT INTO VALUES UPDATE SET DELETE AND OR NOT`. 4 with a value: `IDENT INT_LIT DEC_LIT STR_LIT`. 3 multi-character operators: `NE LE GE`. 8 single-character tokens: `'=' '<' '>' ',' ';' '(' ')' '*'`. And `LEX_ERROR`. |
| **Non-terminal** | A name for a grammatical structure, defined by rules. | 20: `program stmt_list statement sql_stmt select_stmt select_list column_list insert_stmt opt_column_list value_list update_stmt assign_list assignment delete_stmt opt_where condition comparison operand literal comp_op` |
| **Production** | One alternative of a rule. | 43 productions (Bison numbers them 1–43 in `parser.output`) |
| **Start symbol** | The non-terminal that represents a whole input. | `program` (the first rule) |
| **`%empty`** | An alternative that matches nothing (makes a part optional). | `stmt_list`, `opt_column_list`, `opt_where` |

---

## 2. The complete grammar (actions removed)

```
program         : stmt_list ;

stmt_list       : %empty
                | stmt_list statement ;

statement       : sql_stmt ';'
                | error ';' ;

sql_stmt        : select_stmt | insert_stmt | update_stmt | delete_stmt ;

select_stmt     : SELECT select_list FROM IDENT opt_where ;
select_list     : '*'
                | column_list ;
column_list     : IDENT
                | column_list ',' IDENT ;

insert_stmt     : INSERT INTO IDENT opt_column_list VALUES '(' value_list ')' ;
opt_column_list : %empty
                | '(' column_list ')' ;
value_list      : literal
                | value_list ',' literal ;

update_stmt     : UPDATE IDENT SET assign_list opt_where ;
assign_list     : assignment
                | assign_list ',' assignment ;
assignment      : IDENT '=' literal ;

delete_stmt     : DELETE FROM IDENT opt_where ;

opt_where       : %empty
                | WHERE condition ;
condition       : condition OR condition
                | condition AND condition
                | NOT condition
                | '(' condition ')'
                | comparison ;
comparison      : operand comp_op operand ;
operand         : IDENT
                | literal ;
literal         : INT_LIT | DEC_LIT | STR_LIT ;
comp_op         : '=' | NE | '<' | '>' | LE | GE ;
```

Design points visible in the grammar:
* Lists are **left-recursive** (`column_list : column_list ',' IDENT`). Bison handles left recursion
  with a constant stack depth, no matter how long the list is.
* Each statement type starts with its own keyword, so after one token the parser knows which statement it is reading.
* `assignment : IDENT '=' literal` allows only a constant on the right. `SET cgpa = age` is therefore a
  **syntax** error (example P4 below), because QueryGuard has no column copies or arithmetic.
* `condition` is written in the simple, **ambiguous** form (`condition AND condition`). The
  ambiguity is resolved by precedence declarations (section 4).

---

## 3. Bison declarations used (`parser.y` lines 19–95)

| Declaration | Purpose |
|---|---|
| `%code requires { #include "ast.h" }` | puts the AST types into `parser.tab.h`, because the `%union` uses them |
| `%locations` | every symbol gets a location (`@1`, `@2`, …, `yylloc`) |
| `%define parse.error verbose` | error messages say what was found and what was expected |
| `%define parse.lac full` | *LookAhead Correction*: the "expecting ..." list is exact, even where LALR default reductions would hide a valid token |
| `%expect 0` | **any** grammar conflict makes the build fail |
| `%union { char *str; Expr *expr; ... }` | the possible value types of symbols |
| `%token <str> IDENT "identifier"` | declares a token, its value type and its name in messages |
| `%type <expr> condition ...` | value type of non-terminals |
| `%left OR` / `%left AND` / `%precedence NOT` | operator precedence and associativity (section 4) |
| `%destructor { expr_free($$); } <expr>` | how to free a value that error recovery throws away |

### Semantic actions build the AST
Each production has a C action in `{ }`. `$1`, `$2`, … are the values of the right-hand-side symbols,
`$$` is the value of the left-hand side, and `@n` is the location of symbol n:
```
comparison
    : operand comp_op operand   { $$ = expr_compare((CompareOp)$2, $1, $3, LOC(@2)); }
    ;
select_stmt
    : SELECT select_list FROM IDENT opt_where
        { $$ = stmt_select($2, $4, LOC(@4), $5, LOC(@1)); }
    ;
statement
    : sql_stmt ';'
        {
            $1->number = ++statement_count;
            driver_handle_statement($1);   /* semantic analysis + report; frees $1 */
        }
```
`select_list : '*' { $$ = NULL; }`: NULL means "all columns".

---

## 4. Precedence and associativity

The rule `condition : condition OR condition | condition AND condition | NOT condition` is ambiguous on
its own. `a OR b AND c` has two parse trees. Three lines fix the meaning (lowest precedence first):
```
%left       OR
%left       AND
%precedence NOT   /* prefix operator: needs a level, not an associativity */
```
* **Precedence:** NOT binds tighter than AND, and AND tighter than OR (the usual SQL rule).
* **Associativity:** `%left` makes `a AND b AND c` group as `(a AND b) AND c`.
* **Parentheses** override it: `'(' condition ')'`.

Real output, `echo "SELECT * FROM students WHERE age > 1 OR age < 2 AND id = 3;" | ./queryguard --ast`:
```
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
AND is lower in the tree, so it is evaluated first: `age > 1 OR (age < 2 AND id = 3)`.

NOT without and with parentheses (real `--ast` output, tree part only):
```
WHERE NOT age > 20 AND dept = 'CSE'          WHERE NOT (age > 20 AND dept = 'CSE')
`-- where:                                   `-- where:
    `-- AND                                      `-- NOT
        +-- NOT                                      `-- AND
        |   `-- COMPARE >  (1:41)                        +-- COMPARE >  (1:42)
        |       +-- COLUMN age  (1:37)                   |   +-- COLUMN age  (1:38)
        |       `-- INTEGER 20  (1:43)                   |   `-- INTEGER 20  (1:44)
        `-- COMPARE =  (1:55)                            `-- COMPARE =  (1:56)
            +-- COLUMN dept  (1:50)                          +-- COLUMN dept  (1:51)
            `-- STRING 'CSE'  (1:57)                         `-- STRING 'CSE'  (1:58)
```
The two outputs are placed side by side here; the program prints them one at a time.
The reports print them as `((NOT age > 20) AND dept = 'CSE')` and `(NOT (age > 20 AND dept = 'CSE'))`.

---

## 5. How the LALR(1) parser works

Bison builds a **bottom-up, shift-reduce** parser with one token of lookahead (LALR(1)). The automaton
has **78 states** (`build/parser.output`). At each step the parser looks at its state and the next token:
* **shift**: push the token and move to a new state;
* **reduce**: the top of the stack matches the right side of a production; replace it by the
  left-side non-terminal and run the C action (this is where AST nodes are made);
* **accept** at the end of the input; **error** if the table has no entry.

The steps for `SELECT name FROM students;`, taken from a real Bison trace. To get it, a temporary copy
was built with `bison -Dparse.trace` and `yydebug = 1`; that build is not part of the project. Rule
numbers are those in `build/parser.output`.

| Step | Stack (symbols) | Next token read | Action |
|---|---|---|---|
| 1 | (empty) | — | reduce rule 2 `stmt_list → %empty` |
| 2 | stmt_list | `SELECT` | shift |
| 3 | stmt_list SELECT | `identifier` (name) | shift |
| 4 | … SELECT IDENT | — | reduce rule 13 `column_list → IDENT` (creates an `IdentList`) |
| 5 | … SELECT column_list | `FROM` | reduce rule 12 `select_list → column_list` |
| 6 | … SELECT select_list | `FROM` | shift `FROM`; read and shift `identifier` (students) |
| 7 | … SELECT select_list FROM IDENT | `;` | reduce rule 25 `opt_where → %empty` ($$ = NULL) |
| 8 | … FROM IDENT opt_where | — | reduce rule 10 `select_stmt → …` (calls `stmt_select()`) |
| 9 | stmt_list select_stmt | — | reduce rule 6 `sql_stmt → select_stmt` |
| 10 | stmt_list sql_stmt | `;` | shift `;` |
| 11 | stmt_list sql_stmt ';' | — | reduce rule 4 `statement → sql_stmt ';'` → **`driver_handle_statement()`** |
| 12 | stmt_list statement | — | reduce rule 3 `stmt_list → stmt_list statement` |
| 13 | stmt_list | end of input | reduce rule 1 `program → stmt_list`, accept |

"—" means a **default reduction**: the state has only one possible action, so Bison reduces without
reading the next token. Because of step 11, a statement is checked and reported **before** the parser
reads the first token of the next statement.

The same sentence as a **leftmost derivation** (top-down view):
```
program ⇒ stmt_list ⇒ stmt_list statement ⇒ statement ⇒ sql_stmt ';' ⇒ select_stmt ';'
        ⇒ SELECT select_list FROM IDENT opt_where ';'
        ⇒ SELECT column_list FROM IDENT opt_where ';'
        ⇒ SELECT IDENT FROM IDENT opt_where ';'
        ⇒ SELECT IDENT FROM IDENT ';'
```

**One token of lookahead is enough.** After `INSERT INTO students`, the next token decides:
`(` → shift into `opt_column_list : '(' column_list ')'`; `VALUES` → reduce `opt_column_list : %empty`.

---

## 6. Conflicts

* A **shift/reduce conflict** means that in some state, for some lookahead, the parser could either
  shift the token or reduce a rule. Example: after `condition AND condition` with lookahead `OR`, should it
  reduce the AND first, or shift the OR? Precedence answers: AND is higher, so reduce.
* A **reduce/reduce conflict** means two different rules could be reduced on the same lookahead, which
  usually signals a real grammar mistake. A hypothetical example (not in QueryGuard): if both `operand : IDENT`
  and `condition : IDENT` existed, then after `WHERE x` with lookahead `;` the parser could not choose.
* QueryGuard has **0 conflicts of either kind**. `%expect 0` makes the build fail on any conflict, and
  `make` passes. Evidence: `docs/evidence/m4_build.log` (`# conflict lines in build/parser.output:  0`).
* Experiment (in [EXERCISES.md](EXERCISES.md), member B): removing the three precedence lines produces
  **6 shift/reduce conflicts in 3 states** and the build stops. The precedence lines are what make the
  ambiguous condition grammar deterministic.

---

## 7. Grammar examples per statement type

Each example: the SQL, the productions used, and the tree part of the real
`echo "<SQL>" | ./queryguard --ast` output.

### SELECT
```sql
SELECT name, cgpa FROM students;
```
Rules: `select_stmt : SELECT select_list FROM IDENT opt_where`, `select_list : column_list`,
`column_list : column_list ',' IDENT`, `opt_where : %empty`.
```
AST of statement 1:
SELECT  (1:1)
+-- columns: name, cgpa
`-- table: students  (1:24)
```

### WHERE and comparison expressions
```sql
DELETE FROM students WHERE age < 18 OR cgpa < 2.0;
```
Rules: `opt_where : WHERE condition`, `condition : condition OR condition`, `condition : comparison`,
`comparison : operand comp_op operand`, `operand : IDENT`, `operand : literal`, `comp_op : '<'`,
`literal : INT_LIT | DEC_LIT`.
```
AST of statement 1:
DELETE  (1:1)
+-- table: students  (1:13)
`-- where:
    `-- OR
        +-- COMPARE <  (1:32)
        |   +-- COLUMN age  (1:28)
        |   `-- INTEGER 18  (1:34)
        `-- COMPARE <  (1:45)
            +-- COLUMN cgpa  (1:40)
            `-- DECIMAL 2.0  (1:47)
```
A comparison is exactly `operand comp_op operand`: either side may be a column or a literal
(`20 < age` is valid). Chains like `1 < age < 5` are not in the grammar (P5 below).

### INSERT (with and without a column list)
```sql
INSERT INTO students (id, name) VALUES (8, 'Karim');
INSERT INTO courses VALUES (6, 'Networks', 3);
```
Rules: `insert_stmt : INSERT INTO IDENT opt_column_list VALUES '(' value_list ')'`,
`opt_column_list : '(' column_list ')'` or `%empty`, `value_list : value_list ',' literal`.
```
AST of statement 1:
INSERT  (1:1)
+-- table: students  (1:13)
+-- columns: id, name
`-- values  (1:33)
    +-- INTEGER 8  (1:41)
    `-- STRING 'Karim'  (1:44)
```
```
AST of statement 1:
INSERT  (1:1)
+-- table: courses  (1:13)
+-- columns: (none given: all columns in table order)
`-- values  (1:21)
    +-- INTEGER 6  (1:29)
    +-- STRING 'Networks'  (1:32)
    `-- INTEGER 3  (1:44)
```
The grammar accepts any number of values; whether the count matches the table is a **semantic** check.

### UPDATE
```sql
UPDATE students SET cgpa = 3.9, dept = 'EEE' WHERE id = 7;
```
Rules: `update_stmt : UPDATE IDENT SET assign_list opt_where`, `assign_list : assign_list ',' assignment`,
`assignment : IDENT '=' literal`.
```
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
```

### DELETE
```sql
DELETE FROM enrollments WHERE grade = 'F';
```
Rule: `delete_stmt : DELETE FROM IDENT opt_where`. Without WHERE it is still valid syntax. The semantic
phase adds a warning ("affects every row").

### Multiple statements
```
stmt_list : %empty | stmt_list statement ;
statement : sql_stmt ';' | error ';' ;
```
Real output for three lines, the second one with a typo (`FORM`):
```
$ printf "SELECT name FROM students;\nSELECT title FORM courses;\nDELETE FROM enrollments WHERE grade = 'F';\n" | ./queryguard
[stmt 1] line 1: SELECT -> VALID
    table   : students
    columns : name TEXT
error[SYNTAX] line 2, col 14: unexpected identifier, expecting FROM or ','
[stmt 3] line 3: DELETE -> VALID
    table   : enrollments
    where   : grade = 'F'
    checked : 1 comparison, all types compatible

Summary: 3 statements (2 valid, 1 invalid), 1 error, 0 warnings -> INVALID
```
Statement 2 is reported and skipped; statement 3 is still checked.

---

## 8. Syntax error messages (real output)

`yyerror()` (end of `parser.y`) receives Bison's message, removes the prefix `syntax error, `, and reports
it with `diag_error(DIAG_SYNTAX, yylloc.first_line, yylloc.first_column, …)`. The location is that of
the unexpected token.

| # | Input | Output |
|---|---|---|
| P1 | `SELECT name, FROM students;` | `error[SYNTAX] line 1, col 14: unexpected FROM, expecting identifier` |
| P2 | `SELECT name students;` | `error[SYNTAX] line 1, col 13: unexpected identifier, expecting FROM or ','` |
| P3 | `INSERT INTO students VALUES 1, 2;` | `error[SYNTAX] line 1, col 29: unexpected integer literal, expecting '('` |
| P4 | `UPDATE students SET cgpa = age;` | `error[SYNTAX] line 1, col 28: unexpected identifier, expecting integer literal or decimal literal or string literal` |
| P5 | `SELECT * FROM students WHERE age > 1 < 5;` | `error[SYNTAX] line 1, col 38: unexpected '<', expecting AND or OR or ';'` |
| P6 | `SELECT * FROM students WHERE (age > 1;` | `error[SYNTAX] line 1, col 38: unexpected ';', expecting AND or OR or ')'` |
| P7 | `UPDATE students SET WHERE id = 1;` | `error[SYNTAX] line 1, col 21: unexpected WHERE, expecting identifier` |
| P8 | `DELETE students WHERE id = 1;` | `error[SYNTAX] line 1, col 8: unexpected identifier, expecting FROM` |
| P9 | `INSERT INTO courses () VALUES ();` | `error[SYNTAX] line 1, col 22: unexpected ')', expecting identifier` |
| P10 | `SELECT * FROM students` (no `;`) | `error[SYNTAX] line 2, col 1: unexpected end of file, expecting WHERE or ';'` |
| P11 | `SELECT * FROM students;;` | statement 1 VALID, then `error[SYNTAX] line 1, col 24: unexpected ';'` (empty statement) |

**Unsupported SQL is reported honestly.** Words such as JOIN, ORDER, GROUP, LIMIT, NULL, LIKE are lexed as
identifiers. When one of them causes the syntax error, `yyerror()` adds a hint (`is_unsupported_word()`):
```
$ echo "SELECT name FROM students ORDER BY name;" | ./queryguard
error[SYNTAX] line 1, col 27: unexpected identifier, expecting WHERE or ';'
  hint: 'ORDER' is not part of QueryGuard's SQL subset (see README: supported SQL)

Summary: 1 statement (0 valid, 1 invalid), 1 error, 0 warnings -> INVALID
```

---

## 9. Error recovery

```
statement
    : sql_stmt ';'   { ... driver_handle_statement($1); }
    | error ';'      { statement_count++; yyerrok; }
    ;
```
1. On a syntax error Bison calls `yyerror()` (one message).
2. It pops states until it finds one where the special token `error` can be shifted. That is the
   start of a `statement`.
3. It discards input tokens until a `;` arrives, then reduces `statement : error ';'`.
4. `yyerrok` tells Bison that recovery is finished, so the next error is reported normally.
5. Values on the popped stack (identifiers, half-built trees) are freed by the `%destructor`
   declarations, so there are no leaks on bad input (checked with LeakSanitizer).

**Lexical errors use the same path.** The lexer returns `LEX_ERROR`, which no rule accepts, so a syntax
error happens on it. `yyerror()` returns at once in that case (`if (yychar == LEX_ERROR) return;`),
because the lexer has already reported the problem.

**Statement counting.** A statement is counted when its `;` is reduced (`sql_stmt ';'` or `error ';'`).
If the input ends in the middle of a bad statement, no `;` arrives, recovery cannot finish, and
`yyparse()` returns non-zero. Since M4, `main()` then counts that last statement as one more invalid
statement:
```
$ echo "SELECT * FROM students" | ./queryguard
error[SYNTAX] line 2, col 1: unexpected end of file, expecting WHERE or ';'

Summary: 1 statement (0 valid, 1 invalid), 1 error, 0 warnings -> INVALID
```
(Before the M4 fix the summary said "0 statements". Regression tests:
`tests/invalid/m4_x01_unfinished_last_statement_counted.sql`, `m4_l01_lexical_error_in_unfinished_statement.sql`.)
`yyparse()` also gives up when its stack is full: Bison's default limit is 10,000 entries (`YYMAXDEPTH`).
A WHERE condition with 20,000 nested parentheses gave `error[SYNTAX] line 1, col 10025: memory exhausted`,
exit 2, and that statement was counted the same way, as one invalid statement. Bison stops reading at that
point, so a statement that comes after it in the same input is not checked.

**Limitation:** after an error, the rest of that statement is skipped. Two mistakes in the same
statement give only the first message; mistakes in different statements are all reported.
