# QueryGuard — AST and Semantic Analysis

Files: `src/ast.h`, `src/ast.c`, `src/schema.h`, `src/schema.c`, `src/semantic.h`, `src/semantic.c`,
`src/diag.c`. All outputs are real outputs of `./queryguard`; the command for each was
`echo "<SQL>" | ./queryguard`. To save space, most examples leave out the final `Summary:` line and the
blank line before it. Nothing else is removed.

---

## 1. Why an AST is needed

The parser proves that a statement has the right **form**. It cannot know whether `gpa` is a column
or whether `dept = 3` compares compatible types, because those questions need the schema. QueryGuard
therefore separates the work:

```
parser.y  --(builds)-->  AST (a tree of C structs)  --(walked by)-->  semantic.c  --(asks)-->  schema.c
```
Reasons for a tree rather than checking inside the grammar actions:
* **Separation of phases.** The grammar actions stay one line long (`$$ = expr_compare(...)`). All
  meaning checks live in one C file that can be read and tested on its own.
* **Whole-statement view.** INSERT needs the column list *and* the value list at the same time to
  compare their lengths. In a tree both are available.
* **Order of checks.** The table must be known before its columns can be checked. With a tree the
  analyzer chooses that order; it is not tied to the order of the tokens.
* **Precedence is explicit.** `a OR b AND c` is already stored as `OR(a, AND(b, c))`.
* **Positions are kept.** Every node stores a `SrcLoc`, so a semantic error points at the exact column.

---

## 2. AST node structure (`ast.h`)

```c
typedef struct { int line; int col; } SrcLoc;

typedef enum { EXPR_COLUMN, EXPR_LITERAL, EXPR_COMPARE, EXPR_AND, EXPR_OR, EXPR_NOT } ExprKind;
typedef enum { LIT_INTEGER, LIT_DECIMAL, LIT_STRING } LiteralKind;
typedef enum { CMP_EQ, CMP_NE, CMP_LT, CMP_GT, CMP_LE, CMP_GE } CompareOp;

typedef struct Expr {
    ExprKind     kind;
    SrcLoc       loc;      /* column/literal: its own position; compare: the operator */
    char        *text;     /* EXPR_COLUMN: name; EXPR_LITERAL: lexeme as written      */
    LiteralKind  lit;      /* EXPR_LITERAL only */
    CompareOp    op;       /* EXPR_COMPARE only */
    struct Expr *left;     /* COMPARE, AND, OR, NOT */
    struct Expr *right;    /* COMPARE, AND, OR      */
} Expr;
```
One `Expr` type is used for every node of a condition. `kind` says which fields are used:

| kind | text | lit | op | left | right |
|---|---|---|---|---|---|
| EXPR_COLUMN | column name | – | – | – | – |
| EXPR_LITERAL | lexeme (`20`, `3.5`, `'CSE'`) | kind of literal | – | – | – |
| EXPR_COMPARE | – | – | operator | left operand | right operand |
| EXPR_AND / EXPR_OR | – | – | – | left condition | right condition |
| EXPR_NOT | – | – | – | the negated condition | NULL |

Lists: `IdentList` (column names), `ValueList` (INSERT values, each an `EXPR_LITERAL`), `Assignment`
(`SET column = literal`). All are singly linked through `next`.

```c
typedef struct Stmt {
    StmtKind    kind;        /* STMT_SELECT, STMT_INSERT, STMT_UPDATE, STMT_DELETE        */
    int         number;      /* 1-based position in the script                            */
    SrcLoc      loc;         /* position of the first keyword                             */
    char       *table;       /* target table name                                         */
    SrcLoc      table_loc;
    IdentList  *columns;     /* SELECT list or INSERT column list; NULL means "all columns" */
    ValueList  *values;      /* INSERT only                                               */
    SrcLoc      values_loc;  /* INSERT only: position of the VALUES keyword               */
    Assignment *assignments; /* UPDATE only                                               */
    Expr       *where;       /* SELECT/UPDATE/DELETE: optional condition; NULL if absent  */
} Stmt;
```

**Constructors** (`ast.c`), called from the grammar actions: `expr_column()`, `expr_literal()`,
`expr_compare()`, `expr_logical()`, `ident_list_new()`, `ident_list_append()`, `value_list_new()`,
`value_list_append()`, `assignment_new()`, `assignment_append()`, `stmt_select()`, `stmt_insert()`,
`stmt_update()`, `stmt_delete()`. They allocate with `xcalloc()`, which ends the program with exit code
4 if memory runs out. **Destructors** `expr_free()`, `ident_list_free()`, `value_list_free()`,
`assignment_free()` and `stmt_free()` free the node and its strings.

**Printers:** `stmt_print_tree()` (`--ast`) and `expr_print_inline()`. The second prints a condition fully
parenthesised, e.g. `(cgpa >= 3.5 AND dept = 'CSE')`, which makes the parsed precedence visible.

---

## 3. The schema registry (symbol table)

A normal compiler records declared variables in a **symbol table** and looks every use up there.
QueryGuard has no declarations in its input; the "declarations" are a fixed schema compiled into
`schema.c`:

```c
static const ColumnDef students_columns[] = {
    { "id",   TYPE_INTEGER },
    { "name", TYPE_TEXT    },
    { "age",  TYPE_INTEGER },
    { "cgpa", TYPE_DECIMAL },
    { "dept", TYPE_TEXT    },
};
...
static const TableDef tables[] = {
    { "students",    students_columns,    COUNT_OF(students_columns)    },
    { "courses",     courses_columns,     COUNT_OF(courses_columns)     },
    { "enrollments", enrollments_columns, COUNT_OF(enrollments_columns) },
};
```

| Function | Purpose |
|---|---|
| `schema_find_table(name)` | linear search in `tables[]`; returns `const TableDef *` or NULL |
| `schema_find_column(table, name)` | linear search in that table's columns; returns `const ColumnDef *` or NULL |
| `names_equal(a, b)` | ASCII case-insensitive comparison, so SQL names are case-insensitive |
| `schema_suggest_table(name)` / `schema_suggest_column(table, name)` | "did you mean": the closest name by **Levenshtein edit distance** (`edit_distance()`), only if the distance is ≤ 2 and smaller than the typed name's length |
| `data_type_name()`, `data_type_is_numeric()` | `"INTEGER"`, `"DECIMAL"`, `"TEXT"`; INTEGER and DECIMAL are numeric |
| `schema_print()` | `--schema` output |

Case-insensitivity, real output:
```
$ echo "SELECT NAME FROM Students WHERE Dept = 'CSE';" | ./queryguard
[stmt 1] line 1: SELECT -> VALID
    table   : students
    columns : name TEXT
    where   : Dept = 'CSE'
    checked : 1 comparison, all types compatible
```
The report uses the schema's spelling for table and column names (`students`, `name TEXT`) and the
user's spelling inside the condition.

---

## 4. Data types and type compatibility

Three column types: **INTEGER**, **DECIMAL**, **TEXT**. Literals have a kind from the lexer:
`INT_LIT` → INTEGER, `DEC_LIT` → DECIMAL, `STR_LIT` → TEXT (`literal_type()`).

Two different rules, because comparing and storing are different operations:

| Operation | Rule | Code |
|---|---|---|
| **Compare** (WHERE) | numbers compare with numbers (INTEGER ↔ DECIMAL allowed); TEXT only with TEXT | `types_compatible()` |
| **Store** (INSERT value, SET value) | INTEGER ← integer only; DECIMAL ← integer or decimal; TEXT ← `'string'` only | `value_fits()` |

```c
static int types_compatible(DataType a, DataType b)
{
    if (data_type_is_numeric(a) && data_type_is_numeric(b))
        return 1;   /* INTEGER and DECIMAL compare as numbers */
    return a == b;  /* TEXT only with TEXT */
}

static int value_fits(DataType column_type, LiteralKind lit)
{
    switch (column_type) {
    case TYPE_INTEGER: return lit == LIT_INTEGER;
    case TYPE_DECIMAL: return lit == LIT_INTEGER || lit == LIT_DECIMAL;
    case TYPE_TEXT:    return lit == LIT_STRING;
    }
    return 0;
}
```
Why storing is stricter: storing `3.5` into an INTEGER column would lose the fraction, but comparing
`age = 20.0` is harmless. Real examples:
```
$ echo "SELECT name FROM students WHERE age = 20.0 AND cgpa > 3 AND dept = 'CSE';" | ./queryguard
[stmt 1] line 1: SELECT -> VALID
    table   : students
    columns : name TEXT
    where   : ((age = 20.0 AND cgpa > 3) AND dept = 'CSE')
    checked : 3 comparisons, all types compatible

$ echo "INSERT INTO students (id, cgpa) VALUES (9, 4);" | ./queryguard
[stmt 1] line 1: INSERT -> VALID
    table   : students
    values  : id INTEGER <- 9, cgpa DECIMAL <- 4
    omitted : name, age, dept  (no value given)

$ echo "INSERT INTO students (id, age) VALUES (3.5, 20);" | ./queryguard
error[SEMANTIC] line 1, col 40: type mismatch: cannot store DECIMAL literal 3.5 in column 'id' (INTEGER)
  hint: INTEGER columns take whole numbers without quotes, e.g. 20
[stmt 1] line 1: INSERT -> INVALID (1 semantic error)
```
(Each `Summary:` line is left out here; every full output ends with one.)

---

## 5. The entry point: `semantic_check()`, line by line

```c
int semantic_check(const Stmt *s)
{
    const TableDef *t = schema_find_table(s->table);        /* (1) resolve the table      */
    int errors = 0;

    if (t == NULL) {                                         /* (2) S1 unknown table       */
        report_unknown_table(s);
        return 1;   /* without a table, its columns cannot be checked */
    }

    switch (s->kind) {                                       /* (3) statement-specific part */
    case STMT_SELECT: errors += check_select_list(t, s); break;
    case STMT_INSERT: errors += check_insert(t, s);      break;
    case STMT_UPDATE: errors += check_assignments(t, s); break;
    case STMT_DELETE: break;
    }

    if (s->where != NULL)                                    /* (4) WHERE, same for all     */
        errors += check_condition(t, s->where);

    /* S7: legal, but almost always a mistake in practice. */
    if (s->where == NULL && (s->kind == STMT_UPDATE || s->kind == STMT_DELETE)) {   /* (5) */
        diag_warning(s->loc.line, s->loc.col,
                     "%s without WHERE affects every row of table '%s'",
                     stmt_kind_name(s->kind), t->name);
        diag_hint(...);
    }
    return errors;                                           /* (6) 0 = statement is valid  */
}
```
1. Look the table up in the symbol table.
2. If it does not exist, report it and **stop**. This is the *cascade rule*: every column of an
   unknown table would also be "unknown", and those messages would only be noise.
3. Run the part that depends on the statement type.
4. Check the WHERE condition (SELECT, UPDATE, DELETE; INSERT never has one).
5. UPDATE/DELETE without WHERE: a **warning**, not an error.
6. The caller `driver_handle_statement()` (in `main.c`) prints VALID with `semantic_print_summary()`
   when the count is 0, otherwise `INVALID (n semantic errors)`, and then frees the tree.

### Checks performed (from `semantic.h`)

| Id | Check | Kind | Function | Example test |
|---|---|---|---|---|
| S1 | the table exists | error | `report_unknown_table()` | `tests/invalid/m1_s01`, `m1_s02`, `m2_s01`, `m2_s12`, `m2_s15` |
| S2 | every column exists in that table | error | `resolve_column()` | `m1_s03`, `m1_s04`, `m2_s02`, `m2_s08`, `m2_s13` |
| S3 | both sides of a comparison have compatible types | error | `check_comparison()` | `m1_s05` … `m1_s10`, `m2_s11` |
| S4 | a stored value fits its column | error | `check_value()` | `m2_s06`, `m2_s07`, `m2_s09` |
| S5 | INSERT gives exactly one value per target column | error | `check_insert()` | `m2_s03`, `m2_s04` |
| S6 | a target column is not repeated (INSERT list, SET) | error | `check_insert()`, `check_assignments()` | `m2_s05`, `m2_s10` |
| W1 | a column selected twice | warning | `check_select_list()` | `valid/m1_09_*` |
| W2 | a comparison between two constants | warning | `check_comparison()` | `valid/m1_10_*` |
| S7 | UPDATE / DELETE without WHERE | warning | `semantic_check()` | `valid/m2_05_*`, `m2_07_*` |

---

## 6. Unknown table detection (S1)

```c
static void report_unknown_table(const Stmt *s)
{
    const char *guess = schema_suggest_table(s->table);

    diag_error(DIAG_SEMANTIC, s->table_loc.line, s->table_loc.col,
               "unknown table '%s'", s->table);
    if (guess != NULL)
        diag_hint("did you mean '%s'?", guess);
    else
        hint_table_list();
}
```
```
$ echo "SELECT * FROM student;" | ./queryguard
error[SEMANTIC] line 1, col 15: unknown table 'student'
  hint: did you mean 'students'?
[stmt 1] line 1: SELECT -> INVALID (1 semantic error)

$ echo "SELECT * FROM teachers;" | ./queryguard
error[SEMANTIC] line 1, col 15: unknown table 'teachers'
  hint: defined tables: students, courses, enrollments  (run with --schema to see all columns)
[stmt 1] line 1: SELECT -> INVALID (1 semantic error)
```
Cascade rule in action: `SELECT x FROM nowhere WHERE y = 1;` reports **only** the table:
```
error[SEMANTIC] line 1, col 15: unknown table 'nowhere'
  hint: defined tables: students, courses, enrollments  (run with --schema to see all columns)
[stmt 1] line 1: SELECT -> INVALID (1 semantic error)
```

## 7. Unknown column detection (S2)

```c
static const ColumnDef *resolve_column(const TableDef *t, const char *name, SrcLoc loc)
{
    const ColumnDef *col = schema_find_column(t, name);
    ...
    if (col != NULL)
        return col;                                   /* found: return its definition (type) */

    diag_error(DIAG_SEMANTIC, loc.line, loc.col,
               "unknown column '%s' in table '%s'", name, t->name);
    guess = schema_suggest_column(t, name);           /* 1. a close spelling in this table   */
    owner = table_owning_column(name);                /* 2. the column exists in another table */
    if (guess != NULL)       diag_hint("did you mean '%s'?", guess);
    else if (owner != NULL)  diag_hint("'%s' is a column of table '%s', not '%s'", ...);
    else                     hint_column_list(t);     /* 3. list this table's columns         */
    return NULL;
}
```
(In the source the three hint branches are written over several lines.)
`resolve_column()` is used for the SELECT list, the INSERT column list, SET targets and WHERE operands.
The three kinds of hint, real output:
```
$ echo "SELECT name, gpa FROM students;" | ./queryguard
error[SEMANTIC] line 1, col 14: unknown column 'gpa' in table 'students'
  hint: did you mean 'cgpa'?
[stmt 1] line 1: SELECT -> INVALID (1 semantic error)

$ echo "SELECT title FROM students;" | ./queryguard
error[SEMANTIC] line 1, col 8: unknown column 'title' in table 'students'
  hint: 'title' is a column of table 'courses', not 'students'
[stmt 1] line 1: SELECT -> INVALID (1 semantic error)

$ echo "SELECT salary FROM students;" | ./queryguard
error[SEMANTIC] line 1, col 8: unknown column 'salary' in table 'students'
  hint: columns of 'students': id, name, age, cgpa, dept
[stmt 1] line 1: SELECT -> INVALID (1 semantic error)
```

## 8. WHERE validation (S3, W2)

`check_condition()` walks the condition tree recursively:
```c
static int check_condition(const TableDef *t, const Expr *e)
{
    switch (e->kind) {
    case EXPR_COMPARE: return check_comparison(t, e);
    case EXPR_AND:
    case EXPR_OR:      return check_condition(t, e->left) + check_condition(t, e->right);
    case EXPR_NOT:     return check_condition(t, e->left);
    case EXPR_COLUMN:
    case EXPR_LITERAL: break;   /* the grammar never puts a bare operand here */
    }
    return 0;
}
```
(The source puts each `return` on its own line.)
`check_comparison()` finds the type of each side with `operand_type()`. For a literal that is
`literal_type()`; for a column it is `resolve_column()`, which may report S2. Then:
* if both types are known and `types_compatible()` is false → **S3 error**, located at the operator;
* else if both sides are literals → **W2 warning** (the condition does not depend on any row);
* if a column was unknown, the comparison is **not** type-checked (cascade rule, one message per mistake).

Because the walk visits every comparison, several errors in one condition are all reported:
```
$ echo "DELETE FROM enrollments WHERE grade = 4 OR student_id = 'x';" | ./queryguard
error[SEMANTIC] line 1, col 37: type mismatch: cannot compare column 'grade' (TEXT) with INTEGER literal 4
  hint: INTEGER/DECIMAL compare with numbers (no quotes); TEXT compares with 'quoted strings'
error[SEMANTIC] line 1, col 55: type mismatch: cannot compare column 'student_id' (INTEGER) with string literal 'x' (TEXT)
  hint: INTEGER/DECIMAL compare with numbers (no quotes); TEXT compares with 'quoted strings'
[stmt 1] line 1: DELETE -> INVALID (2 semantic errors)

$ echo "SELECT name FROM students WHERE 1 = 1;" | ./queryguard
warning line 1, col 35: condition 1 = 1 compares two constants and does not depend on any column
[stmt 1] line 1: SELECT -> VALID
    table   : students
    columns : name TEXT
    where   : 1 = 1
    checked : 1 comparison, all types compatible
```

## 9. SELECT list (S2, W1)

`check_select_list()` resolves each listed column. A column listed twice is a warning, not an error:
```
$ echo "SELECT name, name FROM students;" | ./queryguard
warning line 1, col 14: column 'name' is selected more than once
[stmt 1] line 1: SELECT -> VALID
    table   : students
    columns : name TEXT, name TEXT
```
`SELECT *` (columns == NULL) needs no check; the report expands it: `columns : * = id, name, age, cgpa, dept`.

## 10. INSERT validation (S2, S6, S5, S4)

`check_insert()` in four steps:
```c
    int ncols = s->columns != NULL ? ident_list_length(s->columns) : t->column_count;
    int nvals = value_list_length(s->values);
```
1. **Column list:** each name must exist (S2), and must not appear twice (S6).
2. **Count (S5):** `nvals != ncols` → one error at the `VALUES` keyword, and **return**. Values are
   matched to columns by position, so with a wrong count the pairs would be meaningless.
3. **Pairing:** value i goes to the i-th listed column, or to the i-th schema column when there is no list.
4. **Type of each value (S4):** `check_value(col, value)` → `value_fits()`.

```
$ echo "INSERT INTO courses VALUES (5, 'Compilers');" | ./queryguard
error[SEMANTIC] line 1, col 21: INSERT has 2 values but 3 target columns
  hint: without a column list, VALUES must give all 3 columns of 'courses' in order: id, title, credits
[stmt 1] line 1: INSERT -> INVALID (1 semantic error)

$ echo "INSERT INTO students (id, id) VALUES (1, 2);" | ./queryguard
error[SEMANTIC] line 1, col 27: column 'id' appears more than once in the INSERT column list
  hint: each column can receive only one value
[stmt 1] line 1: INSERT -> INVALID (1 semantic error)

$ echo "INSERT INTO students (id, name) VALUES ('7', 'Rahim');" | ./queryguard
error[SEMANTIC] line 1, col 41: type mismatch: cannot store string literal '7' in column 'id' (INTEGER)
  hint: INTEGER columns take whole numbers without quotes, e.g. 20
[stmt 1] line 1: INSERT -> INVALID (1 semantic error)
```
A valid INSERT with a column list also reports the columns that receive no value:
```
$ echo "INSERT INTO students (id, name) VALUES (10, 'Nadia');" | ./queryguard
[stmt 1] line 1: INSERT -> VALID
    table   : students
    values  : id INTEGER <- 10, name TEXT <- 'Nadia'
    omitted : age, cgpa, dept  (no value given)
```
(The schema has no NOT NULL or key constraints, so omitting columns is allowed.)

## 11. UPDATE validation (S2, S6, S4, S7)

`check_assignments()` checks each `SET column = literal`: the column exists (S2), it is not assigned
twice (S6), and the value fits (S4). The WHERE part is then checked by `check_condition()` as usual.
```
$ echo "UPDATE students SET cgpa = 3.5, cgpa = 3.6 WHERE id = 1;" | ./queryguard
error[SEMANTIC] line 1, col 33: column 'cgpa' is assigned more than once in SET
  hint: each column can be given only one new value per UPDATE
[stmt 1] line 1: UPDATE -> INVALID (1 semantic error)

$ echo "UPDATE students SET name = 42 WHERE id = 1;" | ./queryguard
error[SEMANTIC] line 1, col 28: type mismatch: cannot store INTEGER literal 42 in column 'name' (TEXT)
  hint: TEXT columns take 'quoted strings'
[stmt 1] line 1: UPDATE -> INVALID (1 semantic error)

$ echo "UPDATE courses SET credits = 4 WHERE title = 3;" | ./queryguard
error[SEMANTIC] line 1, col 44: type mismatch: cannot compare column 'title' (TEXT) with INTEGER literal 3
  hint: INTEGER/DECIMAL compare with numbers (no quotes); TEXT compares with 'quoted strings'
[stmt 1] line 1: UPDATE -> INVALID (1 semantic error)

$ echo "UPDATE students SET cgpa = 4.0;" | ./queryguard
warning line 1, col 1: UPDATE without WHERE affects every row of table 'students'
  hint: add a WHERE condition to limit which rows are changed
[stmt 1] line 1: UPDATE -> VALID
    table   : students
    set     : cgpa DECIMAL <- 4.0
    where   : (none) - every row is affected
```
Note: `SET cgpa = age` (a column on the right) is not a semantic error. It is a **syntax** error, because
the grammar only allows a literal there.

## 12. DELETE validation (S1, S3, S7)

DELETE has no column list, so only the table and the WHERE condition are checked; without WHERE it gets the
S7 warning:
```
$ echo "DELETE FROM enrollments;" | ./queryguard
warning line 1, col 1: DELETE without WHERE affects every row of table 'enrollments'
  hint: add a WHERE condition to limit which rows are deleted
[stmt 1] line 1: DELETE -> VALID
    table   : enrollments
    where   : (none) - every row is affected

Summary: 1 statement (1 valid, 0 invalid), 0 errors, 1 warning -> VALID
```
**Honest note:** UPDATE/DELETE without WHERE is *legal SQL*. QueryGuard warns about it but accepts
it (exit status 0). It is not counted as an error.

---

## 13. Error diagnostics (`diag.c`)

One format for every phase:
```
error[CATEGORY] line L, col C: message        <- diag_error(category, line, col, fmt, ...)
  hint: suggestion                             <- diag_hint(fmt, ...)
warning line L, col C: message                 <- diag_warning(line, col, fmt, ...)
```
* `diag_error()` increments `error_count` and remembers the **first** category in `first_error`.
* `diag_warning()` increments `warning_count` only; warnings never change the exit status.
* Messages go to stderr; `fflush(stdout)` first keeps the order with the report on stdout.
* `diag_set_muted(1)` silences everything while `--tokens` scans the input once for the table.
* The exit status is `diag_first_category()`: 0 none, 1 LEXICAL, 2 SYNTAX, 3 SEMANTIC, 4 USAGE.

### Semantic errors in a multi-statement script
Each statement is checked independently and reported as soon as its `;` is parsed:
```
$ printf "SELECT name FROM students WHERE dept = 'CSE';\nSELECT gpa FROM students;\n" | ./queryguard
[stmt 1] line 1: SELECT -> VALID
    table   : students
    columns : name TEXT
    where   : dept = 'CSE'
    checked : 1 comparison, all types compatible
error[SEMANTIC] line 2, col 8: unknown column 'gpa' in table 'students'
  hint: did you mean 'cgpa'?
[stmt 2] line 2: SELECT -> INVALID (1 semantic error)

Summary: 2 statements (1 valid, 1 invalid), 1 error, 0 warnings -> INVALID
```

---

## 14. The report for valid statements (`semantic_print_summary()`)

| Line | Content |
|---|---|
| `[stmt N] line L: KIND -> VALID` | statement number, line of the first keyword, statement type |
| `table   :` | the schema's spelling of the table |
| `columns :` | SELECT: each column with its type, or `* = ` + all columns |
| `values  :` / `omitted :` | INSERT: `column TYPE <- value` for each value; columns without a value |
| `set     :` | UPDATE: `column TYPE <- value` |
| `where   :` | the condition, fully parenthesised (`expr_print_inline()`), or `(none) - every row is affected` |
| `checked :` | number of comparisons (`count_comparisons()`), all types compatible |

---

## 15. Limits of the semantic analysis (honest list)
* The schema is fixed in the source; there is no CREATE TABLE.
* No constraints (keys, NOT NULL, uniqueness), so INSERT may omit any column.
* Numbers are not range-checked (no evaluation).
* No NULL, no functions, no arithmetic, no joins; these are rejected earlier, by the grammar.
* An unknown table stops the checks of that statement (cascade rule); an unknown column skips the
  type check of its comparison.
