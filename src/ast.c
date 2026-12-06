/*
 * ast.c — construction, destruction and printing of AST nodes.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "ast.h"
#include "diag.h"

/* calloc that never returns NULL: running out of memory ends the program cleanly. */
static void *xcalloc(size_t size)
{
    void *p = calloc(1, size);

    if (p == NULL) {
        fputs("queryguard: out of memory\n", stderr);
        exit(DIAG_USAGE);
    }
    return p;
}

/* ====================== constructors ====================== */

Expr *expr_column(char *name, SrcLoc loc)
{
    Expr *e = xcalloc(sizeof *e);

    e->kind = EXPR_COLUMN;
    e->text = name;
    e->loc  = loc;
    return e;
}

Expr *expr_literal(LiteralKind kind, char *text, SrcLoc loc)
{
    Expr *e = xcalloc(sizeof *e);

    e->kind = EXPR_LITERAL;
    e->lit  = kind;
    e->text = text;
    e->loc  = loc;
    return e;
}

Expr *expr_compare(CompareOp op, Expr *left, Expr *right, SrcLoc op_loc)
{
    Expr *e = xcalloc(sizeof *e);

    e->kind  = EXPR_COMPARE;
    e->op    = op;
    e->left  = left;
    e->right = right;
    e->loc   = op_loc;
    return e;
}

Expr *expr_logical(ExprKind kind, Expr *left, Expr *right, SrcLoc loc)
{
    Expr *e = xcalloc(sizeof *e);

    e->kind  = kind;      /* EXPR_AND, EXPR_OR or EXPR_NOT (right == NULL) */
    e->left  = left;
    e->right = right;
    e->loc   = loc;
    return e;
}

IdentList *ident_list_new(char *name, SrcLoc loc)
{
    IdentList *n = xcalloc(sizeof *n);

    n->name = name;
    n->loc  = loc;
    return n;
}

/* Lists are short (a few columns), so appending at the tail is simple and fine. */
IdentList *ident_list_append(IdentList *list, char *name, SrcLoc loc)
{
    IdentList *n = ident_list_new(name, loc);
    IdentList *p = list;

    if (list == NULL)
        return n;
    while (p->next != NULL)
        p = p->next;
    p->next = n;
    return list;
}

Stmt *stmt_select(IdentList *columns, char *table, SrcLoc table_loc, Expr *where, SrcLoc loc)
{
    Stmt *s = xcalloc(sizeof *s);

    s->kind      = STMT_SELECT;
    s->loc       = loc;
    s->columns   = columns;
    s->table     = table;
    s->table_loc = table_loc;
    s->where     = where;
    return s;
}

/* ====================== destructors ====================== */

void expr_free(Expr *e)
{
    if (e == NULL)
        return;
    expr_free(e->left);
    expr_free(e->right);
    free(e->text);
    free(e);
}

void ident_list_free(IdentList *list)
{
    while (list != NULL) {
        IdentList *next = list->next;

        free(list->name);
        free(list);
        list = next;
    }
}

void stmt_free(Stmt *s)
{
    if (s == NULL)
        return;
    ident_list_free(s->columns);
    expr_free(s->where);
    free(s->table);
    free(s);
}

/* ====================== printing ====================== */

const char *stmt_kind_name(StmtKind kind)
{
    switch (kind) {
    case STMT_SELECT: return "SELECT";
    }
    return "?";
}

const char *compare_op_text(CompareOp op)
{
    switch (op) {
    case CMP_EQ: return "=";
    case CMP_NE: return "<>";
    case CMP_LT: return "<";
    case CMP_GT: return ">";
    case CMP_LE: return "<=";
    case CMP_GE: return ">=";
    }
    return "?";
}

const char *literal_kind_name(LiteralKind kind)
{
    switch (kind) {
    case LIT_INTEGER: return "INTEGER";
    case LIT_DECIMAL: return "DECIMAL";
    case LIT_STRING:  return "STRING";
    }
    return "?";
}

/*
 * Print a condition on one line with explicit parentheses around every
 * AND / OR / NOT, so the precedence chosen by the parser is visible:
 *   a OR b AND c   is printed as   (a OR (b AND c))
 */
void expr_print_inline(FILE *out, const Expr *e)
{
    if (e == NULL)
        return;
    switch (e->kind) {
    case EXPR_COLUMN:
    case EXPR_LITERAL:
        fputs(e->text, out);
        break;
    case EXPR_COMPARE:
        expr_print_inline(out, e->left);
        fprintf(out, " %s ", compare_op_text(e->op));
        expr_print_inline(out, e->right);
        break;
    case EXPR_AND:
    case EXPR_OR:
        fputc('(', out);
        expr_print_inline(out, e->left);
        fputs(e->kind == EXPR_AND ? " AND " : " OR ", out);
        expr_print_inline(out, e->right);
        fputc(')', out);
        break;
    case EXPR_NOT:
        fputs("(NOT ", out);
        expr_print_inline(out, e->left);
        fputc(')', out);
        break;
    }
}

/* ---- tree view (--ast) ---- */

#define PREFIX_MAX 256

/* Print one branch line; `prefix` holds the "|   " guides of the ancestors. */
static void branch(FILE *out, const char *prefix, int last)
{
    fprintf(out, "%s%s", prefix, last ? "`-- " : "+-- ");
}

/* Extend the prefix for children; very deep trees simply stop indenting further. */
static size_t push_prefix(char *prefix, int last)
{
    size_t len = strlen(prefix);

    if (len + 5 < PREFIX_MAX)
        strcat(prefix, last ? "    " : "|   ");
    return len;
}

static void expr_tree(FILE *out, const Expr *e, char *prefix, int last)
{
    size_t saved;

    branch(out, prefix, last);
    switch (e->kind) {
    case EXPR_COLUMN:
        fprintf(out, "COLUMN %s  (%d:%d)\n", e->text, e->loc.line, e->loc.col);
        return;
    case EXPR_LITERAL:
        fprintf(out, "%s %s  (%d:%d)\n", literal_kind_name(e->lit), e->text,
                e->loc.line, e->loc.col);
        return;
    case EXPR_COMPARE:
        fprintf(out, "COMPARE %s  (%d:%d)\n", compare_op_text(e->op), e->loc.line, e->loc.col);
        break;
    case EXPR_AND:
        fputs("AND\n", out);
        break;
    case EXPR_OR:
        fputs("OR\n", out);
        break;
    case EXPR_NOT:
        fputs("NOT\n", out);
        break;
    }
    saved = push_prefix(prefix, last);
    if (e->right != NULL) {
        expr_tree(out, e->left, prefix, 0);
        expr_tree(out, e->right, prefix, 1);
    } else {
        expr_tree(out, e->left, prefix, 1);
    }
    prefix[saved] = '\0';
}

void stmt_print_tree(FILE *out, const Stmt *s)
{
    char prefix[PREFIX_MAX] = "";
    const IdentList *c;

    fprintf(out, "AST of statement %d:\n", s->number);
    fprintf(out, "%s  (%d:%d)\n", stmt_kind_name(s->kind), s->loc.line, s->loc.col);

    branch(out, prefix, 0);
    if (s->columns == NULL) {
        fputs("columns: *\n", out);
    } else {
        fputs("columns:", out);
        for (c = s->columns; c != NULL; c = c->next)
            fprintf(out, " %s%s", c->name, c->next != NULL ? "," : "");
        fputc('\n', out);
    }

    branch(out, prefix, s->where == NULL);
    fprintf(out, "table: %s  (%d:%d)\n", s->table, s->table_loc.line, s->table_loc.col);

    if (s->where != NULL) {
        branch(out, prefix, 1);
        fputs("where:\n", out);
        strcpy(prefix, "    ");
        expr_tree(out, s->where, prefix, 1);
    }
}
