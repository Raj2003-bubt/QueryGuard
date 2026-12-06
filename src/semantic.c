/*
 * semantic.c — checks the MEANING of a syntactically correct statement.
 *
 * The parser guarantees the statement has the right shape; here we look every
 * name up in the schema (our symbol table) and check data types.
 *
 * Cascade rule: if the table is unknown, its columns cannot be resolved, so we
 * report only the table. If a column is unknown, comparisons that use it are
 * not type-checked. Every message therefore points at one real mistake.
 */
#include <stdio.h>
#include <string.h>

#include "diag.h"
#include "schema.h"
#include "semantic.h"

/* ====================== helper hints ====================== */

static void hint_table_list(void)
{
    char buf[256] = "";
    int i;

    for (i = 0; i < schema_table_count(); i++) {
        if (i > 0)
            strncat(buf, ", ", sizeof buf - strlen(buf) - 1);
        strncat(buf, schema_table_at(i)->name, sizeof buf - strlen(buf) - 1);
    }
    diag_hint("defined tables: %s  (run with --schema to see all columns)", buf);
}

static void hint_column_list(const TableDef *t)
{
    char buf[256] = "";
    int i;

    for (i = 0; i < t->column_count; i++) {
        if (i > 0)
            strncat(buf, ", ", sizeof buf - strlen(buf) - 1);
        strncat(buf, t->columns[i].name, sizeof buf - strlen(buf) - 1);
    }
    diag_hint("columns of '%s': %s", t->name, buf);
}

/* If the unknown column exists in a different table, name that table. */
static const TableDef *table_owning_column(const char *column)
{
    int i;

    for (i = 0; i < schema_table_count(); i++)
        if (schema_find_column(schema_table_at(i), column) != NULL)
            return schema_table_at(i);
    return NULL;
}

/* ====================== S1, S2: name resolution ====================== */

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

/* Look a column up in table `t`; report it if missing. Returns NULL if unknown. */
static const ColumnDef *resolve_column(const TableDef *t, const char *name, SrcLoc loc)
{
    const ColumnDef *col = schema_find_column(t, name);
    const char *guess;
    const TableDef *owner;

    if (col != NULL)
        return col;

    diag_error(DIAG_SEMANTIC, loc.line, loc.col,
               "unknown column '%s' in table '%s'", name, t->name);
    guess = schema_suggest_column(t, name);
    owner = table_owning_column(name);
    if (guess != NULL)
        diag_hint("did you mean '%s'?", guess);
    else if (owner != NULL)
        diag_hint("'%s' is a column of table '%s', not '%s'", name, owner->name, t->name);
    else
        hint_column_list(t);
    return NULL;
}

/* ====================== S3: types in WHERE ====================== */

static DataType literal_type(LiteralKind kind)
{
    switch (kind) {
    case LIT_INTEGER: return TYPE_INTEGER;
    case LIT_DECIMAL: return TYPE_DECIMAL;
    case LIT_STRING:  break;
    }
    return TYPE_TEXT;
}

/* Find the data type of a column or literal. Returns 0 if it cannot be known. */
static int operand_type(const TableDef *t, const Expr *e, DataType *type, int *errors)
{
    if (e->kind == EXPR_LITERAL) {
        *type = literal_type(e->lit);
        return 1;
    } else {
        const ColumnDef *col = resolve_column(t, e->text, e->loc);

        if (col == NULL) {
            (*errors)++;
            return 0;
        }
        *type = col->type;
        return 1;
    }
}

static int types_compatible(DataType a, DataType b)
{
    if (data_type_is_numeric(a) && data_type_is_numeric(b))
        return 1;   /* INTEGER and DECIMAL compare as numbers */
    return a == b;  /* TEXT only with TEXT */
}

/* "column 'age' (INTEGER)"  or  "string literal '20' (TEXT)" */
static void describe(char *buf, size_t size, const Expr *e, DataType type)
{
    if (e->kind == EXPR_COLUMN)
        snprintf(buf, size, "column '%s' (%s)", e->text, data_type_name(type));
    else if (e->lit == LIT_STRING)
        snprintf(buf, size, "string literal %s (TEXT)", e->text);
    else
        snprintf(buf, size, "%s literal %s", literal_kind_name(e->lit), e->text);
}

static int check_comparison(const TableDef *t, const Expr *e)
{
    int errors = 0;
    DataType lt, rt;
    int left_known  = operand_type(t, e->left,  &lt, &errors);
    int right_known = operand_type(t, e->right, &rt, &errors);

    if (left_known && right_known && !types_compatible(lt, rt)) {
        char ldesc[128], rdesc[128];

        describe(ldesc, sizeof ldesc, e->left, lt);
        describe(rdesc, sizeof rdesc, e->right, rt);
        diag_error(DIAG_SEMANTIC, e->loc.line, e->loc.col,
                   "type mismatch: cannot compare %s with %s", ldesc, rdesc);
        diag_hint("INTEGER/DECIMAL compare with numbers (no quotes); "
                  "TEXT compares with 'quoted strings'");
        errors++;
    } else if (e->left->kind == EXPR_LITERAL && e->right->kind == EXPR_LITERAL) {
        diag_warning(e->loc.line, e->loc.col,
                     "condition %s %s %s compares two constants and does not depend on any column",
                     e->left->text, compare_op_text(e->op), e->right->text);
    }
    return errors;
}

/* Walk the condition tree; returns the number of errors found. */
static int check_condition(const TableDef *t, const Expr *e)
{
    switch (e->kind) {
    case EXPR_COMPARE:
        return check_comparison(t, e);
    case EXPR_AND:
    case EXPR_OR:
        return check_condition(t, e->left) + check_condition(t, e->right);
    case EXPR_NOT:
        return check_condition(t, e->left);
    case EXPR_COLUMN:
    case EXPR_LITERAL:
        break;   /* the grammar never puts a bare operand here */
    }
    return 0;
}

/* ====================== S4: value fits the column type ====================== */

/*
 * Storing a value (INSERT / UPDATE SET) is stricter than comparing:
 *   INTEGER column <- integer literal only (a decimal would lose its fraction)
 *   DECIMAL column <- integer or decimal literal
 *   TEXT    column <- 'string' literal only
 */
static int value_fits(DataType column_type, LiteralKind lit)
{
    switch (column_type) {
    case TYPE_INTEGER: return lit == LIT_INTEGER;
    case TYPE_DECIMAL: return lit == LIT_INTEGER || lit == LIT_DECIMAL;
    case TYPE_TEXT:    return lit == LIT_STRING;
    }
    return 0;
}

static void hint_for_type(DataType type)
{
    switch (type) {
    case TYPE_INTEGER:
        diag_hint("INTEGER columns take whole numbers without quotes, e.g. 20");
        break;
    case TYPE_DECIMAL:
        diag_hint("DECIMAL columns take numbers without quotes, e.g. 3.75 or 4");
        break;
    case TYPE_TEXT:
        diag_hint("TEXT columns take 'quoted strings'");
        break;
    }
}

/* Check one value against its target column; returns 1 if it is an error. */
static int check_value(const ColumnDef *col, const Expr *value)
{
    if (value_fits(col->type, value->lit))
        return 0;
    if (value->lit == LIT_STRING)
        diag_error(DIAG_SEMANTIC, value->loc.line, value->loc.col,
                   "type mismatch: cannot store string literal %s in column '%s' (%s)",
                   value->text, col->name, data_type_name(col->type));
    else
        diag_error(DIAG_SEMANTIC, value->loc.line, value->loc.col,
                   "type mismatch: cannot store %s literal %s in column '%s' (%s)",
                   literal_kind_name(value->lit), value->text, col->name,
                   data_type_name(col->type));
    hint_for_type(col->type);
    return 1;
}

/* ====================== per statement type ====================== */

/* SELECT list: unknown columns are errors, a repeated column is only a warning (W1). */
static int check_select_list(const TableDef *t, const Stmt *s)
{
    const IdentList *c, *d;
    int errors = 0;

    for (c = s->columns; c != NULL; c = c->next) {
        if (resolve_column(t, c->name, c->loc) == NULL) {
            errors++;
            continue;
        }
        for (d = s->columns; d != c; d = d->next) {
            if (names_equal(d->name, c->name)) {
                diag_warning(c->loc.line, c->loc.col,
                             "column '%s' is selected more than once", c->name);
                break;
            }
        }
    }
    return errors;
}

/*
 * INSERT: S2 unknown column, S6 duplicate target column, S5 arity, S4 value types.
 * Values are matched to columns by position, so when the counts differ the
 * pairs are meaningless: only the arity error is reported then.
 */
static int check_insert(const TableDef *t, const Stmt *s)
{
    const IdentList *c, *d;
    const ValueList *v;
    int errors = 0, i;
    int ncols = s->columns != NULL ? ident_list_length(s->columns) : t->column_count;
    int nvals = value_list_length(s->values);

    for (c = s->columns; c != NULL; c = c->next) {
        if (resolve_column(t, c->name, c->loc) == NULL) {
            errors++;
            continue;
        }
        for (d = s->columns; d != c; d = d->next) {
            if (names_equal(d->name, c->name)) {
                diag_error(DIAG_SEMANTIC, c->loc.line, c->loc.col,
                           "column '%s' appears more than once in the INSERT column list",
                           c->name);
                diag_hint("each column can receive only one value");
                errors++;
                break;
            }
        }
    }

    if (nvals != ncols) {
        diag_error(DIAG_SEMANTIC, s->values_loc.line, s->values_loc.col,
                   "INSERT has %d value%s but %d target column%s",
                   nvals, nvals == 1 ? "" : "s", ncols, ncols == 1 ? "" : "s");
        if (s->columns == NULL) {
            char buf[256] = "";

            for (i = 0; i < t->column_count; i++) {
                if (i > 0)
                    strncat(buf, ", ", sizeof buf - strlen(buf) - 1);
                strncat(buf, t->columns[i].name, sizeof buf - strlen(buf) - 1);
            }
            diag_hint("without a column list, VALUES must give all %d columns of '%s' in order: %s",
                      t->column_count, t->name, buf);
        } else {
            diag_hint("give exactly one value for each listed column");
        }
        return errors + 1;
    }

    /* S4: pair each value with its column (unknown columns were reported above). */
    c = s->columns;
    for (v = s->values, i = 0; v != NULL; v = v->next, i++) {
        const ColumnDef *col = c != NULL ? schema_find_column(t, c->name) : &t->columns[i];

        if (col != NULL)
            errors += check_value(col, v->value);
        if (c != NULL)
            c = c->next;
    }
    return errors;
}

/* UPDATE ... SET: S2 unknown column, S6 column assigned twice, S4 value type. */
static int check_assignments(const TableDef *t, const Stmt *s)
{
    const Assignment *a, *b;
    int errors = 0;

    for (a = s->assignments; a != NULL; a = a->next) {
        const ColumnDef *col = resolve_column(t, a->column, a->loc);
        int repeated = 0;

        if (col == NULL) {
            errors++;
            continue;
        }
        for (b = s->assignments; b != a; b = b->next) {
            if (names_equal(b->column, a->column)) {
                diag_error(DIAG_SEMANTIC, a->loc.line, a->loc.col,
                           "column '%s' is assigned more than once in SET", a->column);
                diag_hint("each column can be given only one new value per UPDATE");
                errors++;
                repeated = 1;
                break;
            }
        }
        if (!repeated)
            errors += check_value(col, a->value);
    }
    return errors;
}

/* ====================== statement level ====================== */

int semantic_check(const Stmt *s)
{
    const TableDef *t = schema_find_table(s->table);
    int errors = 0;

    if (t == NULL) {
        report_unknown_table(s);
        return 1;   /* without a table, its columns cannot be checked */
    }

    switch (s->kind) {
    case STMT_SELECT: errors += check_select_list(t, s); break;
    case STMT_INSERT: errors += check_insert(t, s);      break;
    case STMT_UPDATE: errors += check_assignments(t, s); break;
    case STMT_DELETE: break;
    }

    if (s->where != NULL)
        errors += check_condition(t, s->where);

    /* S7: legal, but almost always a mistake in practice. */
    if (s->where == NULL && (s->kind == STMT_UPDATE || s->kind == STMT_DELETE)) {
        diag_warning(s->loc.line, s->loc.col,
                     "%s without WHERE affects every row of table '%s'",
                     stmt_kind_name(s->kind), t->name);
        diag_hint("add a WHERE condition to limit which rows are %s",
                  s->kind == STMT_UPDATE ? "changed" : "deleted");
    }
    return errors;
}

/* ====================== report for valid statements ====================== */

static int count_comparisons(const Expr *e)
{
    if (e == NULL)
        return 0;
    if (e->kind == EXPR_COMPARE)
        return 1;
    return count_comparisons(e->left) + count_comparisons(e->right);
}

/* SELECT: "* = id, name, ..."  or  "name TEXT, age INTEGER" */
static void print_select_columns(FILE *out, const TableDef *t, const Stmt *s)
{
    const IdentList *c;
    int i;

    fputs("    columns : ", out);
    if (s->columns == NULL) {
        fputs("* =", out);
        for (i = 0; i < t->column_count; i++)
            fprintf(out, " %s%s", t->columns[i].name, i + 1 < t->column_count ? "," : "");
    } else {
        for (c = s->columns; c != NULL; c = c->next) {
            const ColumnDef *col = schema_find_column(t, c->name);

            fprintf(out, "%s %s%s", col->name, data_type_name(col->type),
                    c->next != NULL ? ", " : "");
        }
    }
    fputc('\n', out);
}

/* INSERT: "id INTEGER <- 7, name TEXT <- 'Rahim'"; then the columns that get no value. */
static void print_insert_values(FILE *out, const TableDef *t, const Stmt *s)
{
    const IdentList *c = s->columns;
    const ValueList *v;
    int i, printed = 0;

    fputs("    values  : ", out);
    for (v = s->values, i = 0; v != NULL; v = v->next, i++) {
        const ColumnDef *col = c != NULL ? schema_find_column(t, c->name) : &t->columns[i];

        fprintf(out, "%s %s <- %s%s", col->name, data_type_name(col->type), v->value->text,
                v->next != NULL ? ", " : "");
        if (c != NULL)
            c = c->next;
    }
    fputc('\n', out);

    if (s->columns == NULL)
        return;   /* every column was given */
    for (i = 0; i < t->column_count; i++) {
        for (c = s->columns; c != NULL; c = c->next)
            if (names_equal(c->name, t->columns[i].name))
                break;
        if (c == NULL) {
            fprintf(out, "%s%s", printed ? ", " : "    omitted : ", t->columns[i].name);
            printed = 1;
        }
    }
    if (printed)
        fputs("  (no value given)\n", out);
}

/* UPDATE: "cgpa DECIMAL <- 3.9, dept TEXT <- 'EEE'" */
static void print_assignments(FILE *out, const TableDef *t, const Stmt *s)
{
    const Assignment *a;

    fputs("    set     : ", out);
    for (a = s->assignments; a != NULL; a = a->next) {
        const ColumnDef *col = schema_find_column(t, a->column);

        fprintf(out, "%s %s <- %s%s", col->name, data_type_name(col->type), a->value->text,
                a->next != NULL ? ", " : "");
    }
    fputc('\n', out);
}

void semantic_print_summary(FILE *out, const Stmt *s)
{
    const TableDef *t = schema_find_table(s->table);
    int n;

    fprintf(out, "[stmt %d] line %d: %s -> VALID\n",
            s->number, s->loc.line, stmt_kind_name(s->kind));
    fprintf(out, "    table   : %s\n", t->name);

    switch (s->kind) {
    case STMT_SELECT: print_select_columns(out, t, s); break;
    case STMT_INSERT: print_insert_values(out, t, s);  break;
    case STMT_UPDATE: print_assignments(out, t, s);    break;
    case STMT_DELETE: break;
    }

    if (s->where != NULL) {
        n = count_comparisons(s->where);
        fputs("    where   : ", out);
        expr_print_inline(out, s->where);
        fprintf(out, "\n    checked : %d comparison%s, all types compatible\n",
                n, n == 1 ? "" : "s");
    } else if (s->kind == STMT_UPDATE || s->kind == STMT_DELETE) {
        fputs("    where   : (none) - every row is affected\n", out);
    }
}
