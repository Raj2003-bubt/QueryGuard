/*
 * frontend.h — the interface between main.c and the generated scanner/parser.
 *
 * main.c never touches Flex/Bison internals directly; it only uses these calls.
 */
#ifndef QG_FRONTEND_H
#define QG_FRONTEND_H

#include <stddef.h>
#include <stdio.h>

#include "ast.h"

/* Limits enforced by the lexer and the input reader (reported, never overflowed). */
#define QG_MAX_IDENT_LEN   63          /* characters in an identifier          */
#define QG_MAX_STRING_LEN  255         /* characters inside a string literal   */
#define QG_MAX_INPUT_BYTES (1L << 20)  /* 1 MiB of SQL source                  */

/* ---- lexer.l ---- */
void        lexer_begin(const char *text, size_t len); /* scan from a memory buffer */
void        lexer_end(void);                           /* free all scanner memory   */
int         yylex(void);
const char *lexer_token_category(int token);           /* e.g. "KEYWORD"            */
const char *lexer_token_name(int token);               /* e.g. "SELECT", "SEMICOLON" */
int         lexer_print_tokens(const char *text, size_t len, FILE *out); /* --tokens */

/* ---- parser.y ---- */
int yyparse(void);
int parser_statement_count(void);                      /* statements seen (valid or not) */

/* ---- main.c: called by the parser for every syntactically complete statement.
 *      Runs semantic analysis, prints the report and frees the AST. ---- */
void driver_handle_statement(Stmt *stmt);

#endif /* QG_FRONTEND_H */
