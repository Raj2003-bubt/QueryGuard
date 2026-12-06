# QueryGuard — Practice Exercises

Twelve exercises for all three members. Exercises 1–11 can be **run** in the Ubuntu (WSL) terminal from
the project folder after `make`; exercise 12 is **conceptual** (a design question, no code to run).
Try each one on paper first, then check yourself with the command given. All answers are at the end of
this file and were produced by the real program.

(The older [EXERCISES.md](EXERCISES.md) contains three hands-on *code-change* exercises, one per member.)

---

## Exercises

### Exercise 1 — Predict the tokens
Write down the token table (position, category, token name, lexeme) for:
```sql
SELECT id, cgpa FROM students WHERE cgpa <> 3.25;
```
How many tokens are there? Check: `echo "SELECT id, cgpa FROM students WHERE cgpa <> 3.25;" | ./queryguard --tokens`

### Exercise 2 — Tricky lexemes
Predict the tokens for:
```sql
select NAME from Students where name = 'It''s' and age >= -1;
```
(a) What category does `select` get? (b) Is `'It''s'` one token? (c) Is `-1` one token or two?
(d) Is the statement valid?
Check: `echo "select NAME from Students where name = 'It''s' and age >= -1;" | ./queryguard --tokens`

### Exercise 3 — Find the lexical errors
For each line, say whether there is a **lexical** error. If there is, give the column and the message.
Check each line separately with `echo "<line>" | ./queryguard`.
```
a) SELECT name FROM students WHERE age > 20;
b) SELECT name# FROM students;
c) SELECT name FROM students WHERE cgpa > 3.;
d) SELECT 2nd FROM students;
e) SELECT name FROM students WHERE dept = 'CSE;
```

### Exercise 4 — Find the syntax errors
Each statement has one syntax error. Say which token is unexpected and what the parser expected.
```
a) SELECT FROM students;
b) INSERT students VALUES (1);
c) UPDATE students cgpa = 3.5;
d) DELETE FROM students WHERE;
e) SELECT * FROM students WHERE age > 20 AND;
f) SELECT * FROM students WHERE age 20;
```
Extra question: why do (d), (e) and (f) print no "expecting …" list?

### Exercise 5 — Write valid SQL
Write one statement for each task. Each one must give `-> VALID` and exit status 0.
```
a) Names and CGPA of students older than 22 in the 'EEE' department.
b) Enrol student 7 in course 5 with grade 'A' (without a column list).
c) Change the credits of course 5 to 4.
d) Delete the enrollments of course 5 whose grade is 'F' or 'D'.
e) Titles of courses with 2 to 4 credits (QueryGuard has no BETWEEN).
```

### Exercise 6 — Detect the semantic errors
Predict the error message (and hint) and the exit status.
```
a) SELECT name FROM course;
b) SELECT grade FROM students;
c) SELECT name FROM students WHERE cgpa = 'high';
d) INSERT INTO enrollments VALUES (1, 2);
e) UPDATE courses SET credits = 3.5 WHERE id = 1;
f) INSERT INTO students (age, name) VALUES ('Rahim', 20);
```

### Exercise 7 — First error decides
Predict the complete result of this 4-line script: which lines give errors, of which category, the
`Summary` line, and the exit status.
```
SELECT * FROM students;
SELECT nme FROM students;
SELECT * FROM students WHERE age > ;
SELECT * FROM students WHERE age > 20 $;
```
Check: `printf 'SELECT * FROM students;\nSELECT nme FROM students;\nSELECT * FROM students WHERE age > ;\nSELECT * FROM students WHERE age > 20 $;\n' | ./queryguard; echo $?`

### Exercise 8 — Read the AST
Draw the tree for the condition, then compare with the program:
```sql
SELECT title FROM courses WHERE NOT credits = 3 OR id = 1 AND credits > 2;
```
(a) Which operator is at the root? (b) What does NOT apply to? (c) Write the condition fully
parenthesised. Check: `echo "SELECT title FROM courses WHERE NOT credits = 3 OR id = 1 AND credits > 2;" | ./queryguard --ast`

### Exercise 9 — Explain the grammar productions
List, in order, the productions of `parser.y` that the parser uses to recognise:
```sql
INSERT INTO courses (id, title) VALUES (9, 'AI');
```
Which production makes the column list optional? What does the report say about `credits`?
Check: `echo "INSERT INTO courses (id, title) VALUES (9, 'AI');" | ./queryguard`

### Exercise 10 — Find the implementation
Find the file and line for each item. Use `grep -n` (answers include the commands).
```
a) where the "did you mean" hint is printed
b) where the exit status is chosen
c) where a number like -5 becomes a token
d) where the AST node of a SELECT is created
e) where the "UPDATE/DELETE without WHERE" warning is produced
```

### Exercise 11 — Warning or error?
Predict the output and exit status of:
```sql
SELECT name, name FROM students WHERE 2 > 1;
```
Check: `echo "SELECT name, name FROM students WHERE 2 > 1;" | ./queryguard; echo $?`

### Exercise 12 — Design question (conceptual)
QueryGuard does not support `ORDER BY`. Describe **every** change needed to support
`SELECT … FROM table [WHERE …] [ORDER BY column];`: lexer, parser, AST, semantic analysis, tests.
What new semantic check would be needed? (Do not implement it in the main branch.)

---

## Answers

### Answer 1
11 tokens:
```
LINE:COL  CATEGORY    TOKEN      LEXEME
1:1       KEYWORD     SELECT     SELECT
1:8       IDENTIFIER  IDENT      id
1:10      DELIMITER   COMMA      ,
1:12      IDENTIFIER  IDENT      cgpa
1:17      KEYWORD     FROM       FROM
1:22      IDENTIFIER  IDENT      students
1:31      KEYWORD     WHERE      WHERE
1:37      IDENTIFIER  IDENT      cgpa
1:42      OPERATOR    NE         <>
1:45      DECIMAL     DEC_LIT    3.25
1:49      DELIMITER   SEMICOLON  ;
(11 tokens)
```
The statement is valid (`checked : 1 comparison, all types compatible`).

### Answer 2
```
LINE:COL  CATEGORY    TOKEN      LEXEME
1:1       KEYWORD     SELECT     select
1:8       IDENTIFIER  IDENT      NAME
1:13      KEYWORD     FROM       from
1:18      IDENTIFIER  IDENT      Students
1:27      KEYWORD     WHERE      where
1:33      IDENTIFIER  IDENT      name
1:38      OPERATOR    EQ         =
1:40      STRING      STR_LIT    'It''s'
1:48      KEYWORD     AND        and
1:52      IDENTIFIER  IDENT      age
1:56      OPERATOR    GE         >=
1:59      INTEGER     INT_LIT    -1
1:61      DELIMITER   SEMICOLON  ;
(13 tokens)
```
(a) KEYWORD (`%option caseless`). (b) Yes: `''` is an escaped quote inside the string. (c) One INTEGER
token, because the minus is written directly before the digit. (d) Valid: names are matched
case-insensitively; the report shows `where   : (name = 'It''s' AND age >= -1)`.

### Answer 3
```
a) no error: VALID, exit 0
b) error[LEXICAL] line 1, col 12: invalid character '#'                              exit 1
c) error[LEXICAL] line 1, col 41: invalid character '.'                              exit 1
d) error[LEXICAL] line 1, col 8: malformed number '2nd'
     hint: identifiers must start with a letter or '_'                               exit 1
e) error[LEXICAL] line 1, col 40: unterminated string literal
     hint: close the string with ' on the same line                                  exit 1
```
(c): `3.` is not a decimal (a decimal needs digits after the point). So `3` is an integer, and the lone `.` is an
invalid character. (d): a number glued to letters is matched by the malformed-number rule.

### Answer 4
```
a) error[SYNTAX] line 1, col 8: unexpected FROM, expecting identifier or '*'
b) error[SYNTAX] line 1, col 8: unexpected identifier, expecting INTO
c) error[SYNTAX] line 1, col 17: unexpected identifier, expecting SET
d) error[SYNTAX] line 1, col 27: unexpected ';'
e) error[SYNTAX] line 1, col 42: unexpected ';'
f) error[SYNTAX] line 1, col 34: unexpected integer literal
```
All exit with 2. Extra question: at those points more than four different tokens would be acceptable
(e.g. after WHERE: identifier, integer, decimal or string literal, NOT, `(`). Bison's verbose messages list at
most four expected tokens, and print none when there are more.

### Answer 5 (one correct solution each; all give VALID)
```sql
a) SELECT name, cgpa FROM students WHERE age > 22 AND dept = 'EEE';
b) INSERT INTO enrollments VALUES (7, 5, 'A');
c) UPDATE courses SET credits = 4 WHERE id = 5;
d) DELETE FROM enrollments WHERE course_id = 5 AND (grade = 'F' OR grade = 'D');
e) SELECT title FROM courses WHERE credits >= 2 AND credits <= 4;
```
For (d) the parentheses are needed: without them AND binds tighter and the meaning changes. The real report
for (d) is `where   : (course_id = 5 AND (grade = 'F' OR grade = 'D'))`, `checked : 3 comparisons`.

### Answer 6
```
a) error[SEMANTIC] line 1, col 18: unknown table 'course'
     hint: did you mean 'courses'?                                                   exit 3
b) error[SEMANTIC] line 1, col 8: unknown column 'grade' in table 'students'
     hint: 'grade' is a column of table 'enrollments', not 'students'                exit 3
c) error[SEMANTIC] line 1, col 38: type mismatch: cannot compare column 'cgpa' (DECIMAL) with string literal 'high' (TEXT)
     hint: INTEGER/DECIMAL compare with numbers (no quotes); TEXT compares with 'quoted strings'   exit 3
d) error[SEMANTIC] line 1, col 25: INSERT has 2 values but 3 target columns
     hint: without a column list, VALUES must give all 3 columns of 'enrollments' in order: student_id, course_id, grade   exit 3
e) error[SEMANTIC] line 1, col 30: type mismatch: cannot store DECIMAL literal 3.5 in column 'credits' (INTEGER)
     hint: INTEGER columns take whole numbers without quotes, e.g. 20                exit 3
f) two errors (the values are swapped):
   error[SEMANTIC] line 1, col 42: type mismatch: cannot store string literal 'Rahim' in column 'age' (INTEGER)
     hint: INTEGER columns take whole numbers without quotes, e.g. 20
   error[SEMANTIC] line 1, col 51: type mismatch: cannot store INTEGER literal 20 in column 'name' (TEXT)
     hint: TEXT columns take 'quoted strings'
   [stmt 1] line 1: INSERT -> INVALID (2 semantic errors)                            exit 3
```
Each of (a)–(e) is followed by `[stmt 1] line 1: … -> INVALID (1 semantic error)`.

### Answer 7
```
[stmt 1] line 1: SELECT -> VALID
    table   : students
    columns : * = id, name, age, cgpa, dept
error[SEMANTIC] line 2, col 8: unknown column 'nme' in table 'students'
  hint: did you mean 'name'?
[stmt 2] line 2: SELECT -> INVALID (1 semantic error)
error[SYNTAX] line 3, col 36: unexpected ';', expecting identifier or integer literal or decimal literal or string literal
error[LEXICAL] line 4, col 39: invalid character '$'

Summary: 4 statements (1 valid, 3 invalid), 3 errors, 0 warnings -> INVALID
```
Exit status **3**: the first error (line 2) is semantic, even though a syntax error and a lexical error
come later. The output is in source order because each statement is checked as soon as its `;` is parsed.

### Answer 8
```
`-- where:
    `-- OR
        +-- NOT
        |   `-- COMPARE =  (1:45)
        |       +-- COLUMN credits  (1:37)
        |       `-- INTEGER 3  (1:47)
        `-- AND
            +-- COMPARE =  (1:55)
            |   +-- COLUMN id  (1:52)
            |   `-- INTEGER 1  (1:57)
            `-- COMPARE >  (1:71)
                +-- COLUMN credits  (1:63)
                `-- INTEGER 2  (1:73)
```
(a) OR (lowest precedence). (b) Only to `credits = 3`: NOT binds tighter than AND and OR. (c) The report
prints it as `((NOT credits = 3) OR (id = 1 AND credits > 2))`.

### Answer 9
In the order Bison reduces them (bottom-up):
```
stmt_list       : %empty                                   (start of the script)
column_list     : IDENT                                    (id)
column_list     : column_list ',' IDENT                    (, title)
opt_column_list : '(' column_list ')'
literal         : INT_LIT                                  (9)
value_list      : literal
literal         : STR_LIT                                  ('AI')
value_list      : value_list ',' literal
insert_stmt     : INSERT INTO IDENT opt_column_list VALUES '(' value_list ')'
sql_stmt        : insert_stmt
statement       : sql_stmt ';'          -> driver_handle_statement() -> semantic check
stmt_list       : stmt_list statement
program         : stmt_list                                (end of input)
```
`opt_column_list : %empty | '(' column_list ')'` makes the list optional. The statement is valid, and the
report shows `omitted : credits  (no value given)`.

### Answer 10
```
a) grep -n "did you mean" src/*.c     -> src/semantic.c:66 and :86   (diag_hint("did you mean '%s'?", guess))
b) grep -n "diag_first_category" src/*.c -> src/main.c:201  return (int)diag_first_category();
                                            (the first category is stored in src/diag.c: diag_error())
c) grep -n -- '-?{DIGIT}+' src/lexer.l   -> lines 94 (malformed), 100 (DEC_LIT), 101 (INT_LIT)
d) grep -n "stmt_select" src/parser.y src/ast.c -> parser.y:136 (grammar action), ast.c:147 (constructor)
e) grep -n "without WHERE" src/semantic.c -> semantic.c:378, inside semantic_check()
```

### Answer 11
```
warning line 1, col 14: column 'name' is selected more than once
warning line 1, col 41: condition 2 > 1 compares two constants and does not depend on any column
[stmt 1] line 1: SELECT -> VALID
    table   : students
    columns : name TEXT, name TEXT
    where   : 2 > 1
    checked : 1 comparison, all types compatible

Summary: 1 statement (1 valid, 0 invalid), 0 errors, 2 warnings -> VALID
```
Exit status **0**: warnings never make a statement invalid.

### Answer 12 (conceptual, a design answer; nothing in the project implements it)
1. **Lexer (`lexer.l`):** keyword rules `ORDER` and `BY` (before the identifier rule), plus their entries in
   `lexer_token_category()` and `lexer_token_name()`. Note that `ORDER` and `BY` are currently in the
   `unsupported_words` list of `parser.y`; remove them there.
2. **Parser (`parser.y`):** `%token ORDER "ORDER" BY "BY"`; a new non-terminal
   `opt_order : %empty | ORDER BY IDENT ;` at the end of `select_stmt`. Rebuild and check that
   `%expect 0` still passes (no conflicts).
3. **AST (`ast.h/ast.c`):** a field such as `char *order_column; SrcLoc order_loc;` in `Stmt`, set by
   `stmt_select()`, freed by `stmt_free()`, printed by `stmt_print_tree()`.
4. **Semantic (`semantic.c`):** the new check is that the ORDER BY column exists in the table, with
   `resolve_column()`. The report would add an `order by :` line.
5. **Tests:** a valid case, an unknown ORDER BY column (semantic), `ORDER name` without BY (syntax);
   `make test` and `make asan` must still pass.
