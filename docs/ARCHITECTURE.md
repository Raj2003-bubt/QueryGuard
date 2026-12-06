# QueryGuard — Architecture

QueryGuard is the **front end of a compiler** for a small SQL subset. It reads SQL text, checks it in
three phases (lexical, syntax and semantic) and reports, for every statement, either a short
description (valid) or located error messages (invalid). It does **not** execute SQL and does not
connect to a database: the "database" is a fixed schema compiled into the program.

Every function name, type and output below is taken from the source in `src/`, or from real runs
of the program, recorded with `bash scripts/demo_check.sh`.

---

## 1. The pipeline at a glance

```
            SQL text (file or stdin, at most 1 MiB)
                         |
                         v
   main.c  read_all()  ------------------------------->  one memory buffer
                         |
                         |  (--tokens only: lexer_print_tokens() scans the buffer once, prints a table)
                         v
   lexer.l (Flex)   yylex()  -- token + yylval.str (lexeme copy) + yylloc (line:col) -->
                         |                                         lexical error -> diag_error(LEXICAL)
                         v                                                          returns LEX_ERROR
   parser.y (Bison) yyparse()  pulls tokens one at a time, LALR(1) + LAC
                         |   grammar actions call the ast.c constructors        syntax error -> yyerror()
                         |                                                       -> diag_error(SYNTAX)
                         |   rule  statement : sql_stmt ';'                      recovery: error ';'
                         v
   main.c  driver_handle_statement(Stmt *)       (called once per complete statement)
                         |   --ast: stmt_print_tree()
                         v
   semantic.c semantic_check()  ---- looks names up in ---->  schema.c (symbol table)
                         |                                       semantic error -> diag_error(SEMANTIC)
                         v
        0 errors: semantic_print_summary()   "[stmt N] line L: SELECT -> VALID" + details
        errors  : "[stmt N] line L: SELECT -> INVALID (k semantic errors)"
                         |
                         v  stmt_free()  (the statement's AST is released immediately)
   main.c  "Summary: ..." line;  exit status = diag_first_category()  (0, 1, 2, 3 or 4)
```

The same pipeline as a Mermaid diagram (GitHub renders it):

```mermaid
flowchart TD
    A[SQL source: file or stdin] --> B[main.c read_all: one buffer, max 1 MiB]
    B --> C[lexer.l: Flex scanner yylex]
    C -->|token, yylval, yylloc| D[parser.y: Bison LALR 1 parser yyparse]
    D -->|grammar actions| E[ast.c: AST constructors]
    D -->|sql_stmt ';' complete| F[main.c driver_handle_statement]
    F --> G[semantic.c semantic_check]
    G <-->|look-ups| H[schema.c: predefined tables = symbol table]
    G -->|0 errors| I[semantic_print_summary: VALID report]
    G -->|errors| J[INVALID line]
    C -.->|LEXICAL| K[diag.c diagnostics]
    D -.->|SYNTAX via yyerror| K
    G -.->|SEMANTIC| K
    K --> L[exit status = category of the first error]
```

### The ten steps

| # | Step | Where | What happens |
|---|---|---|---|
| 1 | SQL source input | `main.c: main()`, `read_all()` | Options are parsed; the file (or stdin) is read completely into one buffer. More than 1 MiB (`QG_MAX_INPUT_BYTES`) is a usage error (exit 4). |
| 2 | Lexical analysis | `lexer.l`, `lexer_begin()` | Flex scans the buffer (`yy_scan_bytes`). Whitespace and `-- comments` are skipped. |
| 3 | Token generation | `lexer.l` rules, `YY_USER_ACTION` | Each match returns a token code; identifiers and literals also get a heap copy of their text in `yylval.str`; every token gets its position in `yylloc`. |
| 4 | Syntax analysis | `parser.y`, `yyparse()` | The Bison parser asks `yylex()` for one token at a time and shifts/reduces with its LALR(1) tables. |
| 5 | Grammar validation | `parser.y` rules, `yyerror()` | A token that no rule allows is a syntax error with an exact "expecting ..." list. The parser skips to the next `;` (`error ';'`) and continues. |
| 6 | AST construction | grammar actions + `ast.c` | Every reduction builds a node: `expr_compare()`, `expr_logical()`, `stmt_select()`, `stmt_insert()`, … |
| 7 | Schema registry | `schema.c` | Three read-only tables with typed columns; case-insensitive look-up functions `schema_find_table()` / `schema_find_column()`. |
| 8 | Semantic analysis | `semantic.c: semantic_check()` | Table and column names are resolved, comparison types and stored values are checked, INSERT value counts and repeated target columns are checked. |
| 9 | Diagnostic generation | `diag.c` | One format for all phases: `error[CATEGORY] line L, col C: message`, optional `hint:` lines, `warning ...` lines; counters and first category. |
| 10 | Final report | `main.c`, `semantic_print_summary()` | Per statement: VALID with a description, or INVALID with its error count; then the `Summary:` line; the exit status is the category of the first error. |

**Important design point:** semantic analysis happens **statement by statement while parsing**, not
after the whole file. As soon as Bison reduces `statement : sql_stmt ';'` it calls
`driver_handle_statement()`, which checks, reports and frees that statement. So memory use does not
grow with the number of statements, and output appears in source order.

---

## 2. Module responsibilities

| Module | Files | Responsibility | Main functions / data |
|---|---|---|---|
| Driver (CLI) | `src/main.c` | options, reading input, running the phases, final summary and exit code | `main()`, `read_all()`, `print_usage()`, `driver_handle_statement()` |
| Lexer | `src/lexer.l` (Flex) → `build/lex.yy.c` | characters → tokens with positions; lexical errors | rules section; `update_location()`, `copy_lexeme()`, `lexer_begin()`, `lexer_end()`, `lexer_token_category()`, `lexer_token_name()`, `lexer_print_tokens()` |
| Parser | `src/parser.y` (Bison) → `build/parser.tab.c`, `build/parser.tab.h` | tokens → grammar check → AST; syntax errors and recovery | 43 productions; `yyerror()`, `is_unsupported_word()`, `parser_statement_count()` |
| AST | `src/ast.h`, `src/ast.c` | node types, constructors, destructors, printers | `Expr`, `IdentList`, `ValueList`, `Assignment`, `Stmt`, `SrcLoc`; `expr_*()`, `stmt_*()`, `*_free()`, `expr_print_inline()`, `stmt_print_tree()` |
| Schema | `src/schema.h`, `src/schema.c` | the predefined tables = symbol table; "did you mean" suggestions | `DataType`, `ColumnDef`, `TableDef`; `schema_find_table()`, `schema_find_column()`, `names_equal()`, `schema_suggest_table()`, `schema_suggest_column()`, `schema_print()` |
| Semantic analyzer | `src/semantic.h`, `src/semantic.c` | meaning checks S1–S6, warnings W1, W2, S7; report for valid statements | `semantic_check()`, `semantic_print_summary()`, `resolve_column()`, `check_comparison()`, `check_insert()`, `check_assignments()`, `check_value()` |
| Diagnostics | `src/diag.h`, `src/diag.c` | uniform messages, counters, exit category | `DiagCategory`, `diag_error()`, `diag_warning()`, `diag_hint()`, `diag_set_muted()`, `diag_first_category()` |
| Glue header | `src/frontend.h` | the only interface between `main.c` and the generated scanner/parser; input limits | `QG_MAX_IDENT_LEN` 63, `QG_MAX_STRING_LEN` 255, `QG_MAX_INPUT_BYTES` 1 MiB |
| Build | `Makefile` | runs Bison, then Flex, then GCC; test targets | `all`, `test`, `asan`, `qa`, `versions`, `clean`, `help` |

### Build order (from the `Makefile`)

```
src/parser.y --bison -d -v--> build/parser.tab.c + build/parser.tab.h + build/parser.output
src/lexer.l  --flex-------->  build/lex.yy.c        (it #includes parser.tab.h for the token codes)
all .c files --gcc -c------>  build/*.o  --gcc---->  ./queryguard
```
Bison must run **before** Flex because the scanner returns the token codes (`SELECT`, `IDENT`, …) that
Bison defines in `parser.tab.h`. `-v` writes the LALR automaton to `build/parser.output` (78 states).

---

## 3. Data structures

### 3.1 Token values (`%union` in `parser.y`)
```c
%union {
    char       *str;     /* identifier / literal text (heap copy made by the lexer) */
    Expr       *expr;    /* WHERE condition sub-tree or one literal                 */
    IdentList  *idents;  /* column list                                             */
    ValueList  *values;  /* INSERT ... VALUES (...)                                 */
    Assignment *assigns; /* UPDATE ... SET col = literal, ...                       */
    Stmt       *stmt;    /* complete statement                                      */
    int         op;      /* CompareOp                                               */
}
```
`yylval` (the value of the current token) and `$$`/`$1`… (values of grammar symbols) have this type.

### 3.2 Source locations
`yylloc` (Bison `%locations`) holds `first_line`, `first_column`, `last_line` and `last_column` for each token;
grammar actions copy the start into the AST type `SrcLoc { int line; int col; }` with the macro
`LOC(@n)`.

### 3.3 AST (`ast.h`)
```c
typedef struct Expr {           /* WHERE conditions and literal values */
    ExprKind     kind;          /* EXPR_COLUMN, EXPR_LITERAL, EXPR_COMPARE, EXPR_AND, EXPR_OR, EXPR_NOT */
    SrcLoc       loc;
    char        *text;          /* column name or literal lexeme */
    LiteralKind  lit;           /* LIT_INTEGER, LIT_DECIMAL, LIT_STRING */
    CompareOp    op;            /* CMP_EQ, CMP_NE, CMP_LT, CMP_GT, CMP_LE, CMP_GE */
    struct Expr *left, *right;
} Expr;

typedef struct Stmt {           /* one complete statement */
    StmtKind    kind;           /* STMT_SELECT, STMT_INSERT, STMT_UPDATE, STMT_DELETE */
    int         number;         /* 1-based position in the script */
    SrcLoc      loc;            /* first keyword */
    char       *table;  SrcLoc table_loc;
    IdentList  *columns;        /* SELECT list / INSERT column list; NULL = "all columns" */
    ValueList  *values;  SrcLoc values_loc;   /* INSERT only */
    Assignment *assignments;    /* UPDATE only */
    Expr       *where;          /* NULL if there is no WHERE */
} Stmt;
```
(`ast.h` writes `left` and `right` on two lines, and also `table`/`table_loc` and `values`/`values_loc`; they are joined here to save space.)
`IdentList`, `ValueList` and `Assignment` are singly linked lists. **Ownership:** every `char *` in a
node was `strdup`'d by the lexer (`copy_lexeme()`) and is freed by `stmt_free()`.

### 3.4 Schema (`schema.h`, `schema.c`)
```c
typedef enum { TYPE_INTEGER, TYPE_DECIMAL, TYPE_TEXT } DataType;
typedef struct { const char *name; DataType type; } ColumnDef;
typedef struct { const char *name; const ColumnDef *columns; int column_count; } TableDef;
```
Three constant tables (real output of `./queryguard --schema`):
```
Predefined schema (read-only):
  students(id INTEGER, name TEXT, age INTEGER, cgpa DECIMAL, dept TEXT)
  courses(id INTEGER, title TEXT, credits INTEGER)
  enrollments(student_id INTEGER, course_id INTEGER, grade TEXT)
```

### 3.5 Diagnostics state (`diag.c`)
`error_count`, `warning_count`, `first_error` (a `DiagCategory`) and `muted`. The values of
`DiagCategory` **are** the exit codes: `DIAG_NONE 0`, `DIAG_LEXICAL 1`, `DIAG_SYNTAX 2`,
`DIAG_SEMANTIC 3`, `DIAG_USAGE 4`.

---

## 4. How Flex and Bison work together

1. **Bison defines the tokens.** `%token SELECT "SELECT" …` in `parser.y` becomes `enum yytokentype` in
   `build/parser.tab.h`. Single characters (`'='`, `';'`, `'('`, …) are their own codes.
2. **Flex includes that header** (`#include "parser.tab.h"` in `lexer.l`) and each rule `return`s a code:
   `SELECT { return SELECT; }`, `"<="  { return LE; }`, `","|";"|"("|")"|"*" { return yytext[0]; }`.
3. **Values travel in `yylval`.** For identifiers and literals the lexer sets
   `yylval.str = copy_lexeme();`, a heap copy of the lexeme. Bison moves it into the AST, for example
   `IDENT { $$ = expr_column($1, LOC(@1)); }`.
4. **Positions travel in `yylloc`.** `#define YY_USER_ACTION update_location(yytext, (int)yyleng);` runs
   before every rule and fills `yylloc` from the scanner's `cur_line`/`cur_col` counters.
5. **The parser pulls tokens.** `yyparse()` calls `yylex()` whenever it needs the next lookahead token.
   There is no token list in memory; tokens are produced on demand.
6. **Start and end.** `main()` calls `lexer_begin(buffer, len)` (scan from memory), then `yyparse()`, then
   `lexer_end()` (frees Flex's buffer and global state with `yylex_destroy()`).

---

## 5. How errors travel through the system

| Phase | Detected in | Reported by | Then |
|---|---|---|---|
| Lexical | a `lexer.l` rule (invalid character, malformed number `12abc`, unterminated or double-quoted string, too-long identifier/string, non-ASCII outside a string) | the rule itself: `diag_error(DIAG_LEXICAL, …)` | returns the token `LEX_ERROR`, which **no grammar rule accepts** |
| Syntax | Bison: no action for (state, lookahead) | `yyerror()` → `diag_error(DIAG_SYNTAX, …)`; silent if the lookahead is `LEX_ERROR` (already reported) | recovery rule `statement : error ';'` discards input up to the next `;`; `%destructor`s free discarded values |
| Semantic | `semantic_check()` on a complete statement | `diag_error(DIAG_SEMANTIC, …)` + `diag_hint(…)` | the statement is printed as INVALID; checking continues with the next statement |
| Usage / input | `main()` / `read_all()` | `diag_error(DIAG_USAGE, 0, 0, …)` | exit 4 (bad option, unreadable or too large input, no statements) |

The **first** error's category is stored in `first_error` and becomes the exit status:
`return (int)diag_first_category();` at the end of `main()`. Example (real output of
`./queryguard examples/demo_invalid.sql`, first lines):
```
error[LEXICAL] line 7, col 42: invalid character '&'
error[SYNTAX] line 10, col 18: unexpected WHERE, expecting identifier
error[SEMANTIC] line 13, col 15: unknown table 'student'
  hint: did you mean 'students'?
[stmt 3] line 13: SELECT -> INVALID (1 semantic error)
```
All three phases report in one run; the exit status is **1** because the first error is lexical.

**Why one lexical error does not produce a second, syntax error.** The lexer reports the bad
character and returns `LEX_ERROR`. The parser then has a syntax error on that token, but `yyerror()`
starts with
```c
    if (yychar == LEX_ERROR)
        return;
```
so the user sees exactly one message per mistake.

**Output streams.** Diagnostics go to **stderr**; reports and the summary go to **stdout**. `diag.c`
calls `fflush(stdout)` before writing to stderr, so `2>&1` keeps them in the right order.

---

## 6. Memory management

* Lexemes: `copy_lexeme()` → `strdup`; ownership moves into AST nodes.
* AST nodes: `xcalloc()` in `ast.c` (exits with code 4 if memory runs out).
* Each statement's tree is freed by `stmt_free()` at the end of `driver_handle_statement()`.
* During error recovery Bison discards half-built values; the `%destructor` declarations in
  `parser.y` free them (`free`, `expr_free`, `ident_list_free`, `value_list_free`,
  `assignment_free`, `stmt_free`).
* Flex memory: `lexer_end()` → `yy_delete_buffer()` + `yylex_destroy()`; the input buffer is freed in `main()`.
* Evidence: `make asan` runs every test under AddressSanitizer + UndefinedBehaviorSanitizer +
  LeakSanitizer with no report (`docs/evidence/m4_asan.log`).

---

## 7. Source file map (where to look during the viva)

| Question | File and place |
|---|---|
| Which token categories exist? | `lexer.l` header comment and `lexer_token_category()` |
| How are line/column computed? | `lexer.l: update_location()` + `YY_USER_ACTION` |
| Where are keywords recognised? | `lexer.l`, rules `SELECT { return SELECT; }` … (before the identifier rule) |
| What is the grammar? | `parser.y`, section between the two `%%` (43 productions) |
| How are AND/OR/NOT ordered? | `parser.y`: `%left OR`, `%left AND`, `%precedence NOT` |
| Where does a statement go after parsing? | `parser.y` rule `statement : sql_stmt ';'` → `main.c: driver_handle_statement()` |
| Where is the symbol table? | `schema.c: tables[]` |
| Where are types checked? | `semantic.c: check_comparison()` (WHERE), `check_value()` (INSERT/SET) |
| Where is INSERT checked? | `semantic.c: check_insert()` |
| How is the exit code chosen? | `diag.c: diag_error()` stores the first category; `main.c` returns it |

Detailed walkthroughs: [LEXER_GUIDE.md](LEXER_GUIDE.md), [PARSER_GUIDE.md](PARSER_GUIDE.md),
[SEMANTIC_ANALYSIS_GUIDE.md](SEMANTIC_ANALYSIS_GUIDE.md).
