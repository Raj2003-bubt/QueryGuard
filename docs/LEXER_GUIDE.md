# QueryGuard — Lexer and Flex Walkthrough

File: `src/lexer.l` (Flex 2.6.4 turns it into `build/lex.yy.c`).
All example output below is real output of `./queryguard --tokens`. The token table is shown exactly as
printed; the check result that follows the table is shown only where it contains a lexical error.

---

## 1. Basic ideas

| Term | Meaning | QueryGuard example |
|---|---|---|
| **Lexical analysis** | The first compiler phase: read the source as a stream of characters and group them into meaningful units. It ignores layout (spaces, line breaks) and comments. | `SELECT  name` and `select name` give the same tokens. |
| **Lexeme** | The actual characters in the source that form one unit. | `cgpa`, `>=`, `3.75`, `'CSE'` |
| **Token** | The *kind* of a lexeme, which is what the parser works with. A token may carry a value (the lexeme text). | `IDENT` (value `cgpa`), `GE`, `DEC_LIT` (value `3.75`), `STR_LIT` |
| **Token category** | A group of token kinds, used for reporting. | KEYWORD, IDENTIFIER, INTEGER, DECIMAL, STRING, OPERATOR, DELIMITER |
| **Pattern** | A regular expression that describes all lexemes of one token. | `{ALPHA}{ALNUM}*` describes identifiers |

The parser never sees characters, only tokens. For example, the grammar rule
`comparison : operand comp_op operand` does not care whether the number was written `20` or `-5`.

---

## 2. Structure of `lexer.l`

A Flex file has three sections separated by `%%`:

```
%option ...            <- 1. definitions: options, C code in %{ %}, named patterns
%{ C declarations %}
DIGIT   [0-9]
%%
pattern   { action }   <- 2. rules: one regular expression + C action per token
%%
C functions            <- 3. user code: lexer_begin(), lexer_print_tokens(), ...
```

### Options (lines 19–21)
```
%option noyywrap nounput noinput
%option caseless
%option never-interactive
```
* `noyywrap`: there is only one input; at the end there is no "next file".
* `nounput noinput`: these unused Flex functions are not generated (this avoids compiler warnings).
* `caseless`: **every pattern ignores case**, so `SELECT`, `select` and `SeLeCt` all match the `SELECT` rule.
* `never-interactive`: the input is a memory buffer, not a terminal, so it is read in large blocks.

### Named patterns (lines 70–72)
```
DIGIT   [0-9]
ALPHA   [A-Za-z_]
ALNUM   [A-Za-z0-9_]
```

### The seven token categories (header comment of `lexer.l`)
```
 *   1. KEYWORD      SELECT FROM WHERE INSERT INTO VALUES UPDATE SET DELETE AND OR NOT
 *   2. IDENTIFIER   table / column names            students, cgpa
 *   3. INTEGER      whole numbers, optional sign    20, -5
 *   4. DECIMAL      numbers with a fraction         3.75
 *   5. STRING       single-quoted text, '' escapes  'Rahim', 'O''Brien'
 *   6. OPERATOR     comparison operators            =  <>  !=  <  >  <=  >=
 *   7. DELIMITER    punctuation                     ,  ;  (  )  *
```
The category of each token code is decided by `lexer_token_category()`, and its printed name by
`lexer_token_name()`. Both functions are at the end of `lexer.l`.

---

## 3. How Flex chooses a rule

Flex reads the input and, at each position, tries **all** patterns:
1. **Longest match wins.** The pattern that matches the most characters is chosen.
2. **Tie → first rule wins.** If two patterns match the same length, the one written first is used.

These two rules explain most of the behaviour:
* `SELECT` matches the keyword rule and the identifier rule, both 6 characters → the keyword rule is
  earlier → token `SELECT`. This is why the keywords are listed **before** the identifier rule.
* `selected` (8 characters) matches the identifier rule; the keyword rule only matches 6 characters →
  longest wins → `IDENT selected` (example 8).
* `12abc` matches the malformed-number rule (5 characters) and the integer rule (2 characters) →
  the malformed-number rule wins → lexical error (example 9).

---

## 4. The rules, one by one (`lexer.l` lines 76–185)

### 4.1 Whitespace and comments
```
[ \t\r\n]+              { /* skip whitespace */ }
"--"[^\n]*              { /* skip SQL line comment */ }
```
No `return`, so nothing reaches the parser. `\r` is included, so Windows (CRLF) files work.
A comment runs from `--` to the end of the line.

### 4.2 Keywords
```
SELECT                  { return SELECT; }
FROM                    { return FROM; }
WHERE                   { return WHERE; }
INSERT                  { return INSERT; }
...
NOT                     { return NOT; }
```
There are 12 keywords. The token codes (`SELECT`, `FROM`, …) come from `build/parser.tab.h`, which Bison
generates from the `%token` lines in `parser.y`.

### 4.3 Numbers
```
-?{DIGIT}+("."{DIGIT}+)?{ALPHA}{ALNUM}* { ... "malformed number '%s'" ...; return LEX_ERROR; }
-?{DIGIT}+"."{DIGIT}+   { yylval.str = copy_lexeme(); return DEC_LIT; }
-?{DIGIT}+              { yylval.str = copy_lexeme(); return INT_LIT; }
```
* `-?` means an optional minus sign. It must be written **directly** before the digits (`-5`). In
  `- 5` the `-` stands alone, matches no number rule, and is reported as an invalid character
  (example 10). QueryGuard has no arithmetic, so a lone minus has no meaning.
* A decimal needs digits on both sides of the point: `3.75` and `0.5` are decimals; `3.` and `.5` are not.
* The first rule catches a number glued to letters (`12abc`, `3.5kg`). Without it, `12abc` would
  become two tokens `12` and `abc`, and the error would show up later as a confusing syntax error.

### 4.4 Identifiers
```
{ALPHA}{ALNUM}*         {
                          if (yyleng > QG_MAX_IDENT_LEN) { ... "identifier is too long" ...; return LEX_ERROR; }
                          yylval.str = copy_lexeme();
                          return IDENT;
                        }
```
An identifier starts with a letter or `_`, followed by letters, digits or `_`. The limit is 63
characters (`QG_MAX_IDENT_LEN` in `frontend.h`). The lexer does **not** check whether the name
exists. That is the semantic analyzer's job (phase 3).

### 4.5 String literals
```
'([^'\n]|'')*'          { ...length check (255)...; yylval.str = copy_lexeme(); return STR_LIT; }
'([^'\n]|'')*           { ... "unterminated string literal" ...; yyless(...) if it swallowed a ';'; return LEX_ERROR; }
\"[^"\n]*\"?            { ... "double-quoted text %s is not supported" ...; return LEX_ERROR; }
```
* Inside `'...'` any character except `'` and newline is allowed, and `''` stands for one quote
  (`'O''Brien'`, example 6). Non-ASCII text such as Bangla is allowed inside strings (example 17).
* An unterminated string runs to the end of the line. If it swallowed a `;`, `yyless(keep)` gives
  the characters from that `;` back to the scanner, so the parser can still recover at the `;` and
  check the next statements.
* SQL uses single quotes for text. Double quotes get their own clear message (example 11).

### 4.6 Operators and delimiters
```
"<>"|"!="               { return NE; }
"<="                    { return LE; }
">="                    { return GE; }
"="|"<"|">"             { return yytext[0]; }
","|";"|"("|")"|"*"     { return yytext[0]; }
```
`<>` and `!=` are the same token `NE` (the report prints it as `<>`, see example 5). Single-character tokens
use the character itself as the token code (`'='`, `';'`, …), which Bison allows.
`<=` is chosen over `<` by the longest-match rule.

### 4.7 Invalid characters
```
[\xC2-\xF4][\x80-\xBF]+ { ... "non-ASCII character '%s' outside a string literal" ...; return LEX_ERROR; }
.                       { ... "invalid character '%c'" or "invalid byte 0x%02X" ...; return LEX_ERROR; }
```
The first pattern matches one UTF-8 encoded character (a lead byte followed by continuation bytes), so
a non-ASCII character outside a string gives one clear error instead of several byte errors. The last
rule, `.`, matches any other single character (`&`, `@`, `#`, `$`, …) or a control byte.

### 4.8 End of input
```
<<EOF>>                 { yylloc.first_line = yylloc.last_line = cur_line;
                          yylloc.first_column = yylloc.last_column = cur_col;
                          yyterminate(); }
```
This sets the location to the real end of the input, so a missing final `;` is reported there,
e.g. `error[SYNTAX] line 2, col 1: unexpected end of file, expecting WHERE or ';'`.

---

## 5. Line and column tracking

```c
static int cur_line = 1;
static int cur_col  = 1;

static void update_location(const char *text, int len)
{
    yylloc.first_line   = cur_line;          /* the token starts here */
    yylloc.first_column = cur_col;
    for (i = 0; i < len; i++) {              /* advance over the lexeme */
        if (text[i] == '\n') { cur_line++; cur_col = 1; }
        else                 { cur_col++; }
    }
    yylloc.last_line   = cur_line;
    yylloc.last_column = cur_col > 1 ? cur_col - 1 : 1;
}

#define YY_USER_ACTION update_location(yytext, (int)yyleng);
```
(The function in `lexer.l` declares `int i;` first and writes the `if`/`else` over several lines.)
Flex runs `YY_USER_ACTION` **before every rule action**, including the whitespace and comment rules. So
the counters always point at the next character, and every token knows where it starts.
Example 7 shows a token on line 2: `2:3 KEYWORD WHERE`.

Notes: columns are counted in **bytes**, so a Bangla character inside a string counts as 3 columns
(example 17: the `;` after `'রহিম'` is at column 54). A tab counts as one column.

---

## 6. How the lexer communicates with Bison

| Channel | Set by the lexer | Used by the parser |
|---|---|---|
| return value of `yylex()` | the token code: `return SELECT;`, `return IDENT;`, `return yytext[0];` | to choose shift/reduce |
| `yylval.str` | `copy_lexeme()` = `strdup(yytext)` for identifiers and literals | `$1` in actions, e.g. `IDENT { $$ = expr_column($1, LOC(@1)); }` |
| `yylloc` | `update_location()` via `YY_USER_ACTION` | `@1`, `@2`, … and the location of errors |
| `LEX_ERROR` token | returned after reporting a lexical error | not accepted by any rule, so it triggers error recovery (no second message) |

The parser **pulls** tokens: `yyparse()` calls `yylex()` whenever it needs the next lookahead.
`main()` prepares the scanner with `lexer_begin(buffer, len)` (it uses `yy_scan_bytes`) and releases it
with `lexer_end()`.

`--tokens` (`lexer_print_tokens()`) runs the scanner once over the whole buffer just to print the table,
with diagnostics muted. The real pass afterwards reports each lexical error exactly once.

---

## 7. Tokenization examples (17, all real output)

Command pattern: `echo "<SQL>" | ./queryguard --tokens`

**1. SELECT * FROM students;**
```
LINE:COL  CATEGORY    TOKEN      LEXEME
1:1       KEYWORD     SELECT     SELECT
1:8       DELIMITER   STAR       *
1:10      KEYWORD     FROM       FROM
1:15      IDENTIFIER  IDENT      students
1:23      DELIMITER   SEMICOLON  ;
(5 tokens)
```

**2. select Name from STUDENTS;** (keywords are case-insensitive; identifiers keep their spelling)
```
LINE:COL  CATEGORY    TOKEN      LEXEME
1:1       KEYWORD     SELECT     select
1:8       IDENTIFIER  IDENT      Name
1:13      KEYWORD     FROM       from
1:18      IDENTIFIER  IDENT      STUDENTS
1:26      DELIMITER   SEMICOLON  ;
(5 tokens)
```
The statement is valid: the schema look-up is case-insensitive as well (`names_equal()`).

**3. SELECT name FROM students WHERE age >= 20;** (`>=` is one token, not `>` and `=`)
```
LINE:COL  CATEGORY    TOKEN      LEXEME
1:1       KEYWORD     SELECT     SELECT
1:8       IDENTIFIER  IDENT      name
1:13      KEYWORD     FROM       FROM
1:18      IDENTIFIER  IDENT      students
1:27      KEYWORD     WHERE      WHERE
1:33      IDENTIFIER  IDENT      age
1:37      OPERATOR    GE         >=
1:40      INTEGER     INT_LIT    20
1:42      DELIMITER   SEMICOLON  ;
(9 tokens)
```

**4. SELECT id FROM students WHERE cgpa <> 3.75;** (decimal literal, `<>`)
```
LINE:COL  CATEGORY    TOKEN      LEXEME
1:1       KEYWORD     SELECT     SELECT
1:8       IDENTIFIER  IDENT      id
1:11      KEYWORD     FROM       FROM
1:16      IDENTIFIER  IDENT      students
1:25      KEYWORD     WHERE      WHERE
1:31      IDENTIFIER  IDENT      cgpa
1:36      OPERATOR    NE         <>
1:39      DECIMAL     DEC_LIT    3.75
1:43      DELIMITER   SEMICOLON  ;
(9 tokens)
```

**5. SELECT id FROM students WHERE age != -5;** (`!=` is also `NE`; `-5` is one INTEGER token)
```
LINE:COL  CATEGORY    TOKEN      LEXEME
1:1       KEYWORD     SELECT     SELECT
1:8       IDENTIFIER  IDENT      id
1:11      KEYWORD     FROM       FROM
1:16      IDENTIFIER  IDENT      students
1:25      KEYWORD     WHERE      WHERE
1:31      IDENTIFIER  IDENT      age
1:35      OPERATOR    NE         !=
1:38      INTEGER     INT_LIT    -5
1:40      DELIMITER   SEMICOLON  ;
(9 tokens)
```
The report then prints the condition as `where   : age <> -5`. The AST stores the operator, not its spelling.

**6. INSERT INTO students (id, name) VALUES (7, 'O''Brien');** (escaped quote inside a string)
```
LINE:COL  CATEGORY    TOKEN      LEXEME
1:1       KEYWORD     INSERT     INSERT
1:8       KEYWORD     INTO       INTO
1:13      IDENTIFIER  IDENT      students
1:22      DELIMITER   LPAREN     (
1:23      IDENTIFIER  IDENT      id
1:25      DELIMITER   COMMA      ,
1:27      IDENTIFIER  IDENT      name
1:31      DELIMITER   RPAREN     )
1:33      KEYWORD     VALUES     VALUES
1:40      DELIMITER   LPAREN     (
1:41      INTEGER     INT_LIT    7
1:42      DELIMITER   COMMA      ,
1:44      STRING      STR_LIT    'O''Brien'
1:54      DELIMITER   RPAREN     )
1:55      DELIMITER   SEMICOLON  ;
(15 tokens)
```

**7. A comment and a second line** (`printf 'SELECT name FROM students -- comment\n  WHERE age > 20;\n' | ./queryguard --tokens`)
```
LINE:COL  CATEGORY    TOKEN      LEXEME
1:1       KEYWORD     SELECT     SELECT
1:8       IDENTIFIER  IDENT      name
1:13      KEYWORD     FROM       FROM
1:18      IDENTIFIER  IDENT      students
2:3       KEYWORD     WHERE      WHERE
2:9       IDENTIFIER  IDENT      age
2:13      OPERATOR    GT         >
2:15      INTEGER     INT_LIT    20
2:17      DELIMITER   SEMICOLON  ;
(9 tokens)
```
The comment produced no token; the line counter moved to 2.

**8. SELECT selected FROM students;** (longest match: `selected` is an identifier, not `SELECT` + `ed`)
```
LINE:COL  CATEGORY    TOKEN      LEXEME
1:1       KEYWORD     SELECT     SELECT
1:8       IDENTIFIER  IDENT      selected
1:17      KEYWORD     FROM       FROM
1:22      IDENTIFIER  IDENT      students
1:30      DELIMITER   SEMICOLON  ;
(5 tokens)
```
(Lexically fine; the semantic phase then reports `unknown column 'selected' in table 'students'`.)

**9. SELECT 12abc FROM students;** (malformed number)
```
LINE:COL  CATEGORY    TOKEN      LEXEME
1:1       KEYWORD     SELECT     SELECT
1:8       ERROR       LEX_ERROR  12abc
1:14      KEYWORD     FROM       FROM
1:19      IDENTIFIER  IDENT      students
1:27      DELIMITER   SEMICOLON  ;
(5 tokens)

error[LEXICAL] line 1, col 8: malformed number '12abc'
  hint: identifiers must start with a letter or '_'
```

**10. SELECT name FROM students WHERE age > - 5;** (a minus sign separated from its digits)
```
LINE:COL  CATEGORY    TOKEN      LEXEME
1:1       KEYWORD     SELECT     SELECT
1:8       IDENTIFIER  IDENT      name
1:13      KEYWORD     FROM       FROM
1:18      IDENTIFIER  IDENT      students
1:27      KEYWORD     WHERE      WHERE
1:33      IDENTIFIER  IDENT      age
1:37      OPERATOR    GT         >
1:39      ERROR       LEX_ERROR  -
1:41      INTEGER     INT_LIT    5
1:42      DELIMITER   SEMICOLON  ;
(10 tokens)

error[LEXICAL] line 1, col 39: invalid character '-'
```

**11. SELECT name FROM students WHERE dept = "CSE";** (double quotes)
```
LINE:COL  CATEGORY    TOKEN      LEXEME
1:1       KEYWORD     SELECT     SELECT
1:8       IDENTIFIER  IDENT      name
1:13      KEYWORD     FROM       FROM
1:18      IDENTIFIER  IDENT      students
1:27      KEYWORD     WHERE      WHERE
1:33      IDENTIFIER  IDENT      dept
1:38      OPERATOR    EQ         =
1:40      ERROR       LEX_ERROR  "CSE"
1:45      DELIMITER   SEMICOLON  ;
(9 tokens)

error[LEXICAL] line 1, col 40: double-quoted text "CSE" is not supported
  hint: use single quotes for string literals, e.g. 'Rahim'
```
(To type this in bash, write the SQL inside single quotes: `echo 'SELECT ... "CSE";' | ./queryguard --tokens`.)

**12. SELECT name FROM students WHERE dept = 'CSE;** (unterminated string, and the `;` is given back)
```
LINE:COL  CATEGORY    TOKEN      LEXEME
1:1       KEYWORD     SELECT     SELECT
1:8       IDENTIFIER  IDENT      name
1:13      KEYWORD     FROM       FROM
1:18      IDENTIFIER  IDENT      students
1:27      KEYWORD     WHERE      WHERE
1:33      IDENTIFIER  IDENT      dept
1:38      OPERATOR    EQ         =
1:40      ERROR       LEX_ERROR  'CSE
1:44      DELIMITER   SEMICOLON  ;
(9 tokens)

error[LEXICAL] line 1, col 40: unterminated string literal
  hint: close the string with ' on the same line
```
The lexeme is `'CSE` without the `;`: `yyless()` gave the `;` back, so it is still a separate token.

**13. SELECT name FROM students WHERE age > 20 & cgpa > 3.0;** (invalid character)
```
LINE:COL  CATEGORY    TOKEN      LEXEME
1:1       KEYWORD     SELECT     SELECT
1:8       IDENTIFIER  IDENT      name
1:13      KEYWORD     FROM       FROM
1:18      IDENTIFIER  IDENT      students
1:27      KEYWORD     WHERE      WHERE
1:33      IDENTIFIER  IDENT      age
1:37      OPERATOR    GT         >
1:39      INTEGER     INT_LIT    20
1:42      ERROR       LEX_ERROR  &
1:44      IDENTIFIER  IDENT      cgpa
1:49      OPERATOR    GT         >
1:51      DECIMAL     DEC_LIT    3.0
1:54      DELIMITER   SEMICOLON  ;
(13 tokens)

error[LEXICAL] line 1, col 42: invalid character '&'
```

**14. SELECT নাম FROM students;** (non-ASCII outside a string)
```
LINE:COL  CATEGORY    TOKEN      LEXEME
1:1       KEYWORD     SELECT     SELECT
1:8       ERROR       LEX_ERROR  ন
1:11      ERROR       LEX_ERROR  া
1:14      ERROR       LEX_ERROR  ম
1:18      KEYWORD     FROM       FROM
1:23      IDENTIFIER  IDENT      students
1:31      DELIMITER   SEMICOLON  ;
(7 tokens)

error[LEXICAL] line 1, col 8: non-ASCII character 'ন' outside a string literal
  hint: names, keywords and operators must be ASCII; non-ASCII text is allowed inside '...' strings
error[LEXICAL] line 1, col 11: non-ASCII character 'া' outside a string literal
  hint: names, keywords and operators must be ASCII; non-ASCII text is allowed inside '...' strings
error[LEXICAL] line 1, col 14: non-ASCII character 'ম' outside a string literal
  hint: names, keywords and operators must be ASCII; non-ASCII text is allowed inside '...' strings
```
The word নাম consists of three Unicode characters (ন, the vowel sign া, ম), each 3 bytes in UTF-8. So
there are three errors, 3 columns apart (columns count bytes).

**15. UPDATE students SET cgpa = 3.9, dept = 'EEE' WHERE id = 7;**
```
LINE:COL  CATEGORY    TOKEN      LEXEME
1:1       KEYWORD     UPDATE     UPDATE
1:8       IDENTIFIER  IDENT      students
1:17      KEYWORD     SET        SET
1:21      IDENTIFIER  IDENT      cgpa
1:26      OPERATOR    EQ         =
1:28      DECIMAL     DEC_LIT    3.9
1:31      DELIMITER   COMMA      ,
1:33      IDENTIFIER  IDENT      dept
1:38      OPERATOR    EQ         =
1:40      STRING      STR_LIT    'EEE'
1:46      KEYWORD     WHERE      WHERE
1:52      IDENTIFIER  IDENT      id
1:55      OPERATOR    EQ         =
1:57      INTEGER     INT_LIT    7
1:58      DELIMITER   SEMICOLON  ;
(15 tokens)
```
The same `=` token is an assignment after `SET` and a comparison after `WHERE`. The *grammar* decides
which, not the lexer.

**16. DELETE FROM enrollments WHERE grade = 'A' AND NOT (course_id = 2);**
```
LINE:COL  CATEGORY    TOKEN      LEXEME
1:1       KEYWORD     DELETE     DELETE
1:8       KEYWORD     FROM       FROM
1:13      IDENTIFIER  IDENT      enrollments
1:25      KEYWORD     WHERE      WHERE
1:31      IDENTIFIER  IDENT      grade
1:37      OPERATOR    EQ         =
1:39      STRING      STR_LIT    'A'
1:43      KEYWORD     AND        AND
1:47      KEYWORD     NOT        NOT
1:51      DELIMITER   LPAREN     (
1:52      IDENTIFIER  IDENT      course_id
1:62      OPERATOR    EQ         =
1:64      INTEGER     INT_LIT    2
1:65      DELIMITER   RPAREN     )
1:66      DELIMITER   SEMICOLON  ;
(15 tokens)
```

**17. SELECT name FROM students WHERE name = 'রহিম';** (non-ASCII *inside* a string is fine)
```
LINE:COL  CATEGORY    TOKEN      LEXEME
1:1       KEYWORD     SELECT     SELECT
1:8       IDENTIFIER  IDENT      name
1:13      KEYWORD     FROM       FROM
1:18      IDENTIFIER  IDENT      students
1:27      KEYWORD     WHERE      WHERE
1:33      IDENTIFIER  IDENT      name
1:38      OPERATOR    EQ         =
1:40      STRING      STR_LIT    'রহিম'
1:54      DELIMITER   SEMICOLON  ;
(9 tokens)
```

---

## 8. Things to remember for the viva

* The lexer only decides **what kind** of word each piece is. `students` and `teachers` are both
  identifiers; only the semantic phase knows that `teachers` is not a table.
* `12abc` is a **lexical** error; `12 abc` is lexically fine (two tokens) and fails later in the parser.
* Keyword rules come before the identifier rule (tie → first rule); `selected` is still an identifier
  (longest match).
* `%option caseless` makes keywords case-insensitive; the schema look-up (`names_equal()`) makes table
  and column names case-insensitive.
* Every token carries its position (`YY_USER_ACTION`), which is why every error has a line and column.
* After a lexical error the token `LEX_ERROR` makes the parser skip to the next `;`. `yyerror()` stays
  silent for that token, so there is one message per mistake.
