/*
 * main.c — QueryGuard command-line driver.
 *
 *   queryguard [--tokens] [file.sql | -]
 *
 * Reads SQL from a file (or stdin), runs the compiler front end and exits with:
 *   0 = all statements valid   1 = lexical error   2 = syntax error
 *   3 = semantic error         4 = usage / input error
 * (the category of the FIRST error found decides the code).
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "ast.h"
#include "diag.h"
#include "frontend.h"
#include "schema.h"
#include "semantic.h"

#define QG_VERSION "0.4.0-m4"

static int show_ast    = 0;   /* --ast  */
static int valid_count = 0;   /* statements that passed every check */

static void print_usage(FILE *out)
{
    fputs("Usage: queryguard [options] [file.sql | -]\n"
          "Validates a script of SQL statements (lexical, syntax, semantic checks).\n"
          "Reads standard input when no file (or '-') is given.\n"
          "\n"
          "Options:\n"
          "  --tokens    print the token table before checking\n"
          "  --ast       print the abstract syntax tree of each statement\n"
          "  --schema    print the predefined schema and exit\n"
          "  --version   print version and exit\n"
          "  --help      print this help and exit\n"
          "\n"
          "Exit status: 0 valid, 1 lexical error, 2 syntax error,\n"
          "             3 semantic error, 4 usage/input error\n", out);
}

/*
 * Read the whole input into memory (at most QG_MAX_INPUT_BYTES) so that it can be
 * scanned twice (--tokens, then parsing). Returns NULL after reporting an error.
 */
static char *read_all(FILE *in, const char *name, size_t *out_len)
{
    size_t cap = 4096, len = 0;
    char *buf = malloc(cap);

    if (buf == NULL) {
        diag_error(DIAG_USAGE, 0, 0, "out of memory");
        return NULL;
    }
    for (;;) {
        size_t n;

        if (len == cap) {
            char *bigger;

            if (cap >= (size_t)QG_MAX_INPUT_BYTES) {
                if (fgetc(in) == EOF && !ferror(in))
                    break;          /* exactly at the limit: still accepted */
                diag_error(DIAG_USAGE, 0, 0, "input '%s' is larger than %ld bytes",
                           name, (long)QG_MAX_INPUT_BYTES);
                free(buf);
                return NULL;
            }
            cap *= 2;
            bigger = realloc(buf, cap);
            if (bigger == NULL) {
                diag_error(DIAG_USAGE, 0, 0, "out of memory");
                free(buf);
                return NULL;
            }
            buf = bigger;
        }
        n = fread(buf + len, 1, cap - len, in);
        len += n;
        if (n == 0) {
            if (ferror(in)) {
                diag_error(DIAG_USAGE, 0, 0, "cannot read '%s'", name);
                free(buf);
                return NULL;
            }
            break; /* EOF */
        }
    }
    *out_len = len;
    return buf;
}

/*
 * Phase 3 driver: the parser calls this for every statement whose syntax is
 * correct. We optionally print its AST, run the semantic analyzer, report the
 * result, and free the tree.
 */
void driver_handle_statement(Stmt *stmt)
{
    int errors;

    if (show_ast) {
        stmt_print_tree(stdout, stmt);
        putchar('\n');
    }

    errors = semantic_check(stmt);
    if (errors == 0) {
        valid_count++;
        semantic_print_summary(stdout, stmt);
    } else {
        printf("[stmt %d] line %d: %s -> INVALID (%d semantic error%s)\n",
               stmt->number, stmt->loc.line, stmt_kind_name(stmt->kind),
               errors, errors == 1 ? "" : "s");
    }
    stmt_free(stmt);
}

int main(int argc, char **argv)
{
    const char *path = NULL;
    int show_tokens = 0;
    FILE *in;
    char *source;
    size_t source_len = 0;
    int i, statements, unfinished;

    for (i = 1; i < argc; i++) {
        if (strcmp(argv[i], "--tokens") == 0) {
            show_tokens = 1;
        } else if (strcmp(argv[i], "--ast") == 0) {
            show_ast = 1;
        } else if (strcmp(argv[i], "--schema") == 0) {
            schema_print(stdout);
            return 0;
        } else if (strcmp(argv[i], "--help") == 0 || strcmp(argv[i], "-h") == 0) {
            print_usage(stdout);
            return 0;
        } else if (strcmp(argv[i], "--version") == 0) {
            printf("QueryGuard %s\n", QG_VERSION);
            return 0;
        } else if (argv[i][0] == '-' && argv[i][1] != '\0') {
            diag_error(DIAG_USAGE, 0, 0, "unknown option '%s'", argv[i]);
            print_usage(stderr);
            return DIAG_USAGE;
        } else if (path != NULL) {
            diag_error(DIAG_USAGE, 0, 0, "only one input file may be given");
            return DIAG_USAGE;
        } else {
            path = argv[i];
        }
    }

    if (path == NULL || strcmp(path, "-") == 0) {
        in = stdin;
        path = "<stdin>";
    } else {
        in = fopen(path, "rb");
        if (in == NULL) {
            diag_error(DIAG_USAGE, 0, 0, "cannot open file '%s'", path);
            return DIAG_USAGE;
        }
    }

    source = read_all(in, path, &source_len);
    if (in != stdin)
        fclose(in);
    if (source == NULL)
        return DIAG_USAGE;

    /* Phase 1 (optional display): token table. Diagnostics are muted here;
     * the real pass below reports them exactly once. */
    if (show_tokens) {
        diag_set_muted(1);
        lexer_print_tokens(source, source_len, stdout);
        diag_set_muted(0);
        putchar('\n');
    }

    /* Phases 1-3: the parser pulls tokens from the lexer on demand and hands
     * each complete statement to driver_handle_statement() for semantic checks. */
    lexer_begin(source, source_len);
    unfinished = yyparse() != 0;
    lexer_end();
    free(source);

    /* yyparse() gives up (non-zero) when error recovery reaches the end of the input
     * (last statement had an error and no ';') or its stack overflows ("memory exhausted").
     * Either way the grammar never counted that statement: count it as one more invalid one. */
    statements = parser_statement_count() + unfinished;
    if (statements == 0 && diag_error_count() == 0)
        diag_error(DIAG_USAGE, 0, 0, "no SQL statements found in '%s'", path);

    printf("\nSummary: %d statement%s (%d valid, %d invalid), %d error%s, %d warning%s -> %s\n",
           statements, statements == 1 ? "" : "s", valid_count, statements - valid_count,
           diag_error_count(), diag_error_count() == 1 ? "" : "s",
           diag_warning_count(), diag_warning_count() == 1 ? "" : "s",
           diag_error_count() == 0 ? "VALID" : "INVALID");

    return (int)diag_first_category();
}
