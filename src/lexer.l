/*
 * lexer.l — QueryGuard lexical analyzer (Flex).
 *
 * Turns SQL text into tokens for the Bison parser. Token categories:
 *   1. KEYWORD      SELECT FROM WHERE INSERT INTO VALUES UPDATE SET DELETE AND OR NOT
 *   2. IDENTIFIER   table / column names            students, cgpa
 *   3. INTEGER      whole numbers, optional sign    20, -5
 *   4. DECIMAL      numbers with a fraction         3.75
 *   5. STRING       single-quoted text, '' escapes  'Rahim', 'O''Brien'
 *   6. OPERATOR     comparison operators            =  <>  !=  <  >  <=  >=
 *   7. DELIMITER    punctuation                     ,  ;  (  )  *
 * Whitespace (including \r from Windows files) and "-- comments" are skipped.
 *
 * Every token records its line and column in yylloc (Bison %locations).
 * Malformed input is reported as a LEXICAL error and returned as LEX_ERROR,
 * which no grammar rule accepts, so the parser then skips to the next ';'.
 */

%option noyywrap nounput noinput
%option caseless
%option never-interactive

%{
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "diag.h"
#include "frontend.h"
#include "parser.tab.h"

/* Position of the NEXT character to be scanned (1-based). */
static int cur_line = 1;
static int cur_col  = 1;

/* Runs before every rule action: stamp the token's location, then advance. */
static void update_location(const char *text, int len)
{
    int i;

    yylloc.first_line   = cur_line;
    yylloc.first_column = cur_col;
    for (i = 0; i < len; i++) {
        if (text[i] == '\n') {
            cur_line++;
            cur_col = 1;
        } else {
            cur_col++;
        }
    }
    yylloc.last_line   = cur_line;
    yylloc.last_column = cur_col > 1 ? cur_col - 1 : 1;
}

#define YY_USER_ACTION update_location(yytext, (int)yyleng);

/* Copy the current lexeme for the parser; the parser/AST owns and frees it. */
static char *copy_lexeme(void)
{
    char *s = strdup(yytext);

    if (s == NULL) {
        fputs("queryguard: out of memory\n", stderr);
        exit(DIAG_USAGE);
    }
    return s;
}
%}

DIGIT   [0-9]
ALPHA   [A-Za-z_]
ALNUM   [A-Za-z0-9_]

%%

[ \t\r\n]+              { /* skip whitespace */ }
"--"[^\n]*              { /* skip SQL line comment */ }

  /* ---- 1. keywords (listed before IDENTIFIER so they win ties) ---- */
SELECT                  { return SELECT; }
FROM                    { return FROM; }
WHERE                   { return WHERE; }
INSERT                  { return INSERT; }
INTO                    { return INTO; }
VALUES                  { return VALUES; }
UPDATE                  { return UPDATE; }
SET                     { return SET; }
DELETE                  { return DELETE; }
AND                     { return AND; }
OR                      { return OR; }
NOT                     { return NOT; }

  /* ---- 3/4. numbers (a number glued to letters is malformed) ---- */
-?{DIGIT}+("."{DIGIT}+)?{ALPHA}{ALNUM}* {
                          diag_error(DIAG_LEXICAL, yylloc.first_line, yylloc.first_column,
                                     "malformed number '%s'", yytext);
                          diag_hint("identifiers must start with a letter or '_'");
                          return LEX_ERROR;
                        }
-?{DIGIT}+"."{DIGIT}+   { yylval.str = copy_lexeme(); return DEC_LIT; }
-?{DIGIT}+              { yylval.str = copy_lexeme(); return INT_LIT; }

  /* ---- 2. identifiers ---- */
{ALPHA}{ALNUM}*         {
                          if (yyleng > QG_MAX_IDENT_LEN) {
                              diag_error(DIAG_LEXICAL, yylloc.first_line, yylloc.first_column,
                                         "identifier is too long (%d characters, limit %d)",
                                         (int)yyleng, QG_MAX_IDENT_LEN);
                              return LEX_ERROR;
                          }
                          yylval.str = copy_lexeme();
                          return IDENT;
                        }

  /* ---- 5. strings: '...' with '' as an escaped quote, single line ---- */
'([^'\n]|'')*'          {
                          if (yyleng - 2 > QG_MAX_STRING_LEN) {
                              diag_error(DIAG_LEXICAL, yylloc.first_line, yylloc.first_column,
                                         "string literal is too long (limit %d characters)",
                                         QG_MAX_STRING_LEN);
                              return LEX_ERROR;
                          }
                          yylval.str = copy_lexeme();
                          return STR_LIT;
                        }
'([^'\n]|'')*           {
                          /* If the bad string swallowed a ';', give the rest back to the
                           * scanner (yyless) so the parser can still recover at that ';'
                           * and check the following statements. The token has no '\n',
                           * so only the column needs to be moved back. */
                          char *semi = strchr(yytext, ';');

                          diag_error(DIAG_LEXICAL, yylloc.first_line, yylloc.first_column,
                                     "unterminated string literal");
                          diag_hint("close the string with ' on the same line");
                          if (semi != NULL) {
                              int keep = (int)(semi - yytext);

                              cur_col -= (int)yyleng - keep;
                              yyless(keep);
                          }
                          return LEX_ERROR;
                        }
\"[^"\n]*\"?            {
                          diag_error(DIAG_LEXICAL, yylloc.first_line, yylloc.first_column,
                                     "double-quoted text %s is not supported", yytext);
                          diag_hint("use single quotes for string literals, e.g. 'Rahim'");
                          return LEX_ERROR;
                        }

  /* ---- 6. comparison operators ---- */
"<>"|"!="               { return NE; }
"<="                    { return LE; }
">="                    { return GE; }
"="|"<"|">"             { return yytext[0]; }

  /* ---- 7. delimiters ---- */
","|";"|"("|")"|"*"     { return yytext[0]; }

  /* ---- anything else is not part of the language ---- */
[\xC2-\xF4][\x80-\xBF]+ {
                          /* one UTF-8 encoded character (e.g. Bangla text) = one error */
                          diag_error(DIAG_LEXICAL, yylloc.first_line, yylloc.first_column,
                                     "non-ASCII character '%s' outside a string literal", yytext);
                          diag_hint("names, keywords and operators must be ASCII; "
                                    "non-ASCII text is allowed inside '...' strings");
                          return LEX_ERROR;
                        }
.                       {
                          unsigned char c = (unsigned char)yytext[0];
                          if (c >= 32 && c < 127)
                              diag_error(DIAG_LEXICAL, yylloc.first_line, yylloc.first_column,
                                         "invalid character '%c'", c);
                          else
                              diag_error(DIAG_LEXICAL, yylloc.first_line, yylloc.first_column,
                                         "invalid byte 0x%02X", c);
                          return LEX_ERROR;
                        }

<<EOF>>                 {
                          /* report "end of file" errors at the real end position */
                          yylloc.first_line = yylloc.last_line = cur_line;
                          yylloc.first_column = yylloc.last_column = cur_col;
                          yyterminate();
                        }

%%

/* ------------------------------------------------------------------ */
/* Interface used by main.c (declared in frontend.h)                  */
/* ------------------------------------------------------------------ */

static YY_BUFFER_STATE input_buffer = NULL;

void lexer_begin(const char *text, size_t len)
{
    cur_line = 1;
    cur_col  = 1;
    input_buffer = yy_scan_bytes(text, (int)len);
}

void lexer_end(void)
{
    if (input_buffer != NULL) {
        yy_delete_buffer(input_buffer);
        input_buffer = NULL;
    }
    yylex_destroy();   /* resets Flex's global state so lexing can restart */
}

const char *lexer_token_category(int token)
{
    switch (token) {
    case SELECT: case FROM: case WHERE: case INSERT: case INTO: case VALUES:
    case UPDATE: case SET: case DELETE: case AND: case OR: case NOT:
        return "KEYWORD";
    case IDENT:     return "IDENTIFIER";
    case INT_LIT:   return "INTEGER";
    case DEC_LIT:   return "DECIMAL";
    case STR_LIT:   return "STRING";
    case NE: case LE: case GE: case '=': case '<': case '>':
        return "OPERATOR";
    case ',': case ';': case '(': case ')': case '*':
        return "DELIMITER";
    case LEX_ERROR: return "ERROR";
    default:        return "UNKNOWN";
    }
}

const char *lexer_token_name(int token)
{
    switch (token) {
    case SELECT:    return "SELECT";
    case FROM:      return "FROM";
    case WHERE:     return "WHERE";
    case INSERT:    return "INSERT";
    case INTO:      return "INTO";
    case VALUES:    return "VALUES";
    case UPDATE:    return "UPDATE";
    case SET:       return "SET";
    case DELETE:    return "DELETE";
    case AND:       return "AND";
    case OR:        return "OR";
    case NOT:       return "NOT";
    case IDENT:     return "IDENT";
    case INT_LIT:   return "INT_LIT";
    case DEC_LIT:   return "DEC_LIT";
    case STR_LIT:   return "STR_LIT";
    case NE:        return "NE";
    case LE:        return "LE";
    case GE:        return "GE";
    case '=':       return "EQ";
    case '<':       return "LT";
    case '>':       return "GT";
    case ',':       return "COMMA";
    case ';':       return "SEMICOLON";
    case '(':       return "LPAREN";
    case ')':       return "RPAREN";
    case '*':       return "STAR";
    case LEX_ERROR: return "LEX_ERROR";
    default:        return "?";
    }
}

/* --tokens: scan the whole buffer and print one row per token. */
int lexer_print_tokens(const char *text, size_t len, FILE *out)
{
    int token;
    int count = 0;

    lexer_begin(text, len);
    fprintf(out, "%-9s %-11s %-10s %s\n", "LINE:COL", "CATEGORY", "TOKEN", "LEXEME");
    while ((token = yylex()) != 0) {
        char where[32];

        snprintf(where, sizeof where, "%d:%d", yylloc.first_line, yylloc.first_column);
        fprintf(out, "%-9s %-11s %-10s %s\n", where,
                lexer_token_category(token), lexer_token_name(token), yytext);
        if (token == IDENT || token == INT_LIT || token == DEC_LIT || token == STR_LIT)
            free(yylval.str);
        count++;
    }
    fprintf(out, "(%d token%s)\n", count, count == 1 ? "" : "s");
    lexer_end();
    return count;
}
