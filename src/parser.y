/*
 * parser.y — QueryGuard syntax analyzer (Bison, LALR(1)).
 *
 * MILESTONE M0 SKELETON: recognises a script of statements of the form
 *     SELECT * FROM table ;
 *     SELECT col1, col2 FROM table ;
 * WHERE, INSERT, UPDATE, DELETE, the AST and semantic checks arrive in M1/M2.
 * All tokens of the full language are already declared so the lexer is complete.
 *
 * Error recovery: a bad statement is reported, then the parser skips to the
 * next ';' (the `error ';'` rule) and keeps checking the remaining statements.
 */

%{
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "diag.h"
#include "frontend.h"

void yyerror(const char *msg);

static int statement_count = 0;
%}

/* Track line/column of every symbol (yylloc / @n). */
%locations
/* Explain *what* was expected in syntax errors. */
%define parse.error verbose
/* The grammar must stay conflict-free: any shift/reduce conflict fails the build. */
%expect 0

%union {
    char *str;   /* identifier and literal text (heap copy made by the lexer) */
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

%type <str> select_stmt

/* Free heap strings of tokens thrown away during error recovery. */
%destructor { free($$); } <str>

%%

program
    : stmt_list
    ;

stmt_list
    : %empty
    | stmt_list statement
    ;

/* A statement is only reported as OK once its terminating ';' has been seen. */
statement
    : select_stmt ';'
        {
            statement_count++;
            printf("[stmt %d] line %d: SELECT from '%s' -- syntax OK\n",
                   statement_count, @1.first_line, $1);
            free($1);
        }
    | error ';'
        {
            statement_count++;
            yyerrok;
        }
    ;

/* Value of select_stmt = the table name (M1 replaces this with an AST node). */
select_stmt
    : SELECT select_list FROM IDENT   { $$ = $4; }
    ;

select_list
    : '*'
    | column_list
    ;

column_list
    : IDENT                  { free($1); }
    | column_list ',' IDENT  { free($3); }
    ;

%%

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
}

int parser_statement_count(void)
{
    return statement_count;
}
