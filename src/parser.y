/*
 * parser.y — QueryGuard syntax analyzer (Bison, LALR(1)).
 *
 * MILESTONE M2: the four statement types of the QueryGuard SQL subset.
 *     SELECT * | col {, col} FROM table [WHERE condition] ;
 *     INSERT INTO table [( col {, col} )] VALUES ( literal {, literal} ) ;
 *     UPDATE table SET col = literal {, col = literal} [WHERE condition] ;
 *     DELETE FROM table [WHERE condition] ;
 *     condition: comparisons joined by AND / OR / NOT, with parentheses.
 *
 * The parser checks only the FORM of each statement and builds an AST
 * (see ast.h). Each complete statement is handed to the driver
 * (driver_handle_statement in main.c), which runs the semantic analyzer.
 *
 * Error recovery: a bad statement is reported, then the parser skips to the
 * next ';' (the `error ';'` rule) and keeps checking the remaining statements.
 */

%code requires {
#include "ast.h"
}

%{
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "ast.h"
#include "diag.h"
#include "frontend.h"
#include "schema.h"   /* names_equal() */

void yyerror(const char *msg);

static int statement_count = 0;

/* Convert a Bison location (@n) into the AST's SrcLoc. */
#define LOC(at) ((SrcLoc){ (at).first_line, (at).first_column })
%}

/* Track line/column of every symbol (yylloc / @n). */
%locations
/* Explain *what* was expected in syntax errors. */
%define parse.error verbose
/* LAC (lookahead correction): LALR default reductions can hide valid tokens from
 * the "expecting ..." list (e.g. WHERE after a table name). LAC re-checks the
 * lookahead so the list is exact. It does not change which inputs are accepted. */
%define parse.lac full
/* The grammar must stay conflict-free: any shift/reduce conflict fails the build. */
%expect 0

%union {
    char       *str;     /* identifier / literal text (heap copy made by the lexer) */
    Expr       *expr;    /* WHERE condition sub-tree or one literal                 */
    IdentList  *idents;  /* column list                                             */
    ValueList  *values;  /* INSERT ... VALUES (...)                                 */
    Assignment *assigns; /* UPDATE ... SET col = literal, ...                       */
    Stmt       *stmt;    /* complete statement                                      */
    int         op;      /* CompareOp                                               */
}

/* ---- keywords ---- */
%token SELECT "SELECT" FROM "FROM" WHERE "WHERE"
%token INSERT "INSERT" INTO "INTO" VALUES "VALUES"
%token UPDATE "UPDATE" SET "SET" DELETE "DELETE"
%token AND "AND" OR "OR" NOT "NOT"
/* ---- identifiers and literals (carry their text) ---- */
%token <str> IDENT   "identifier"
%token <str> INT_LIT "integer literal"
%token <str> DEC_LIT "decimal literal"
%token <str> STR_LIT "string literal"
/* ---- multi-character operators ('=' '<' '>' ',' ';' '(' ')' '*' are char tokens) ---- */
%token NE "<>" LE "<=" GE ">="
/* ---- returned by the lexer for malformed input; never accepted by the grammar ---- */
%token LEX_ERROR "invalid token"

%type <stmt>    sql_stmt select_stmt insert_stmt update_stmt delete_stmt
%type <idents>  select_list column_list opt_column_list
%type <values>  value_list
%type <assigns> assign_list assignment
%type <expr>    opt_where condition comparison operand literal
%type <op>      comp_op

/* Operator precedence, lowest first:  a OR b AND NOT c  =  a OR (b AND (NOT c)) */
%left       OR
%left       AND
%precedence NOT   /* prefix operator: needs a level, not an associativity */

/* Free values thrown away during error recovery (no leaks on bad input). */
%destructor { free($$); }            <str>
%destructor { expr_free($$); }       <expr>
%destructor { ident_list_free($$); } <idents>
%destructor { value_list_free($$); } <values>
%destructor { assignment_free($$); } <assigns>
%destructor { stmt_free($$); }       <stmt>

%%

/* ---------------- script ---------------- */

program
    : stmt_list
    ;

stmt_list
    : %empty
    | stmt_list statement
    ;

/* A statement is complete (and analysed) only once its ';' has been seen. */
statement
    : sql_stmt ';'
        {
            $1->number = ++statement_count;
            driver_handle_statement($1);   /* semantic analysis + report; frees $1 */
        }
    | error ';'
        {
            statement_count++;
            yyerrok;
        }
    ;

/* Each statement type starts with its own keyword, so the choice needs no lookahead tricks. */
sql_stmt
    : select_stmt   { $$ = $1; }
    | insert_stmt   { $$ = $1; }
    | update_stmt   { $$ = $1; }
    | delete_stmt   { $$ = $1; }
    ;

/* ---------------- SELECT ---------------- */

select_stmt
    : SELECT select_list FROM IDENT opt_where
        { $$ = stmt_select($2, $4, LOC(@4), $5, LOC(@1)); }
    ;

select_list
    : '*'           { $$ = NULL; /* NULL means "all columns" */ }
    | column_list   { $$ = $1; }
    ;

column_list
    : IDENT                   { $$ = ident_list_new($1, LOC(@1)); }
    | column_list ',' IDENT   { $$ = ident_list_append($1, $3, LOC(@3)); }
    ;

/* ---------------- INSERT ---------------- */

/* One row of literal values. Without a column list, the values fill all columns
 * of the table in schema order (checked by the semantic analyzer). */
insert_stmt
    : INSERT INTO IDENT opt_column_list VALUES '(' value_list ')'
        { $$ = stmt_insert($3, LOC(@3), $4, $7, LOC(@5), LOC(@1)); }
    ;

opt_column_list
    : %empty                { $$ = NULL; /* NULL means "all columns" */ }
    | '(' column_list ')'   { $$ = $2; }
    ;

value_list
    : literal                  { $$ = value_list_new($1); }
    | value_list ',' literal   { $$ = value_list_append($1, $3); }
    ;

/* ---------------- UPDATE ---------------- */

update_stmt
    : UPDATE IDENT SET assign_list opt_where
        { $$ = stmt_update($2, LOC(@2), $4, $5, LOC(@1)); }
    ;

assign_list
    : assignment                   { $$ = $1; }
    | assign_list ',' assignment   { $$ = assignment_append($1, $3); }
    ;

/* The new value must be a literal: QueryGuard has no arithmetic or column copies. */
assignment
    : IDENT '=' literal   { $$ = assignment_new($1, LOC(@1), $3); }
    ;

/* ---------------- DELETE ---------------- */

delete_stmt
    : DELETE FROM IDENT opt_where
        { $$ = stmt_delete($3, LOC(@3), $4, LOC(@1)); }
    ;

/* ---------------- WHERE condition ---------------- */

opt_where
    : %empty            { $$ = NULL; }
    | WHERE condition   { $$ = $2; }
    ;

condition
    : condition OR condition    { $$ = expr_logical(EXPR_OR,  $1, $3, LOC(@2)); }
    | condition AND condition   { $$ = expr_logical(EXPR_AND, $1, $3, LOC(@2)); }
    | NOT condition             { $$ = expr_logical(EXPR_NOT, $2, NULL, LOC(@1)); }
    | '(' condition ')'         { $$ = $2; }
    | comparison                { $$ = $1; }
    ;

comparison
    : operand comp_op operand   { $$ = expr_compare((CompareOp)$2, $1, $3, LOC(@2)); }
    ;

operand
    : IDENT     { $$ = expr_column($1, LOC(@1)); }
    | literal   { $$ = $1; }
    ;

literal
    : INT_LIT   { $$ = expr_literal(LIT_INTEGER, $1, LOC(@1)); }
    | DEC_LIT   { $$ = expr_literal(LIT_DECIMAL, $1, LOC(@1)); }
    | STR_LIT   { $$ = expr_literal(LIT_STRING,  $1, LOC(@1)); }
    ;

comp_op
    : '='   { $$ = CMP_EQ; }
    | NE    { $$ = CMP_NE; }
    | '<'   { $$ = CMP_LT; }
    | '>'   { $$ = CMP_GT; }
    | LE    { $$ = CMP_LE; }
    | GE    { $$ = CMP_GE; }
    ;

%%

/*
 * Common SQL words that QueryGuard's subset does not support. They are lexed as
 * identifiers; when one causes a syntax error we say so honestly.
 */
static const char *const unsupported_words[] = {
    "JOIN", "INNER", "LEFT", "RIGHT", "ON", "ORDER", "GROUP", "BY", "HAVING",
    "LIMIT", "OFFSET", "DISTINCT", "AS", "LIKE", "IN", "BETWEEN", "IS", "NULL",
    "UNION", "CREATE", "DROP", "ALTER", "TABLE", "DEFAULT", "TRUE", "FALSE", NULL
};

static int is_unsupported_word(const char *word)
{
    int i;

    for (i = 0; unsupported_words[i] != NULL; i++)
        if (names_equal(unsupported_words[i], word))
            return 1;
    return 0;
}

/* Called by Bison on a syntax error; yylloc is the location of the bad token. */
void yyerror(const char *msg)
{
    const char *prefix = "syntax error, ";

    /* The lexer already reported this token as a LEXICAL error: don't repeat it. */
    if (yychar == LEX_ERROR)
        return;

    if (strncmp(msg, prefix, strlen(prefix)) == 0)
        msg += strlen(prefix);
    diag_error(DIAG_SYNTAX, yylloc.first_line, yylloc.first_column, "%s", msg);

    if (yychar == IDENT && is_unsupported_word(yylval.str))
        diag_hint("'%s' is not part of QueryGuard's SQL subset (see README: supported SQL)",
                  yylval.str);
}

int parser_statement_count(void)
{
    return statement_count;
}
