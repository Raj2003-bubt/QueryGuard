/*
 * ast.h — Abstract Syntax Tree built by the Bison parser.
 *
 * The parser only checks *form* (syntax) and builds these nodes.
 * The semantic analyzer (semantic.c) later walks the tree and checks *meaning*.
 *
 * Ownership: every char* inside a node is heap memory owned by that node
 * (the lexer strdup's it, the parser moves it into the node). Free a whole
 * statement with stmt_free().
 */
#ifndef QG_AST_H
#define QG_AST_H

#include <stdio.h>

/* A position in the SQL source (1-based). */
typedef struct {
    int line;
    int col;
} SrcLoc;

/* ---------------- expressions (WHERE conditions) ---------------- */

typedef enum {
    EXPR_COLUMN,   /* a column name:       age            */
    EXPR_LITERAL,  /* a constant:          20, 3.5, 'CSE' */
    EXPR_COMPARE,  /* left <op> right:     age >= 20      */
    EXPR_AND,      /* left AND right                      */
    EXPR_OR,       /* left OR right                       */
    EXPR_NOT       /* NOT left                            */
} ExprKind;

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

/* ---------------- name lists (SELECT list, INSERT column list) ---------------- */

typedef struct IdentList {
    char             *name;
    SrcLoc            loc;
    struct IdentList *next;
} IdentList;

/* ---------------- INSERT values and UPDATE assignments ---------------- */

/* VALUES (v1, v2, ...): each value is an EXPR_LITERAL node. */
typedef struct ValueList {
    Expr             *value;
    struct ValueList *next;
} ValueList;

/* SET column = literal, ... */
typedef struct Assignment {
    char              *column;
    SrcLoc             loc;     /* position of the column name */
    Expr              *value;   /* EXPR_LITERAL                */
    struct Assignment *next;
} Assignment;

/* ---------------- statements ---------------- */

typedef enum { STMT_SELECT, STMT_INSERT, STMT_UPDATE, STMT_DELETE } StmtKind;

typedef struct Stmt {
    StmtKind    kind;
    int         number;      /* 1-based position in the script */
    SrcLoc      loc;         /* position of the first keyword  */
    char       *table;       /* target table name               */
    SrcLoc      table_loc;
    IdentList  *columns;     /* SELECT list or INSERT column list; NULL means "all columns" */
    ValueList  *values;      /* INSERT only                                               */
    SrcLoc      values_loc;  /* INSERT only: position of the VALUES keyword               */
    Assignment *assignments; /* UPDATE only                                               */
    Expr       *where;       /* SELECT/UPDATE/DELETE: optional condition; NULL if absent  */
} Stmt;

/* ---------------- constructors (take ownership of char* arguments) ---------------- */

Expr      *expr_column(char *name, SrcLoc loc);
Expr      *expr_literal(LiteralKind kind, char *text, SrcLoc loc);
Expr      *expr_compare(CompareOp op, Expr *left, Expr *right, SrcLoc op_loc);
Expr      *expr_logical(ExprKind kind, Expr *left, Expr *right, SrcLoc loc); /* AND/OR/NOT */

IdentList *ident_list_new(char *name, SrcLoc loc);
IdentList *ident_list_append(IdentList *list, char *name, SrcLoc loc);

ValueList  *value_list_new(Expr *value);
ValueList  *value_list_append(ValueList *list, Expr *value);
Assignment *assignment_new(char *column, SrcLoc loc, Expr *value);
Assignment *assignment_append(Assignment *list, Assignment *item);

Stmt      *stmt_select(IdentList *columns, char *table, SrcLoc table_loc,
                       Expr *where, SrcLoc loc);
Stmt      *stmt_insert(char *table, SrcLoc table_loc, IdentList *columns,
                       ValueList *values, SrcLoc values_loc, SrcLoc loc);
Stmt      *stmt_update(char *table, SrcLoc table_loc, Assignment *assignments,
                       Expr *where, SrcLoc loc);
Stmt      *stmt_delete(char *table, SrcLoc table_loc, Expr *where, SrcLoc loc);

/* ---------------- destructors (all accept NULL) ---------------- */

void expr_free(Expr *e);
void ident_list_free(IdentList *list);
void value_list_free(ValueList *list);
void assignment_free(Assignment *list);
void stmt_free(Stmt *s);

/* ---------------- small helpers ---------------- */

int ident_list_length(const IdentList *list);
int value_list_length(const ValueList *list);

/* ---------------- printing ---------------- */

const char *stmt_kind_name(StmtKind kind);         /* "SELECT", "INSERT", ... */
const char *compare_op_text(CompareOp op);         /* "=", "<>", ... */
const char *literal_kind_name(LiteralKind kind);   /* "INTEGER", ... */
void        expr_print_inline(FILE *out, const Expr *e); /* fully parenthesised */
void        stmt_print_tree(FILE *out, const Stmt *s);   /* --ast tree view     */

#endif /* QG_AST_H */
