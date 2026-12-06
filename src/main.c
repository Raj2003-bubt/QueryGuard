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

#include "diag.h"
#include "frontend.h"

#define QG_VERSION "0.1.0-m0"

static void print_usage(FILE *out)
{
    fputs("Usage: queryguard [options] [file.sql | -]\n"
          "Validates a script of SQL statements (lexical, syntax, semantic checks).\n"
          "Reads standard input when no file (or '-') is given.\n"
          "\n"
          "Options:\n"
          "  --tokens    print the token table before checking\n"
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

int main(int argc, char **argv)
{
    const char *path = NULL;
    int show_tokens = 0;
    FILE *in;
    char *source;
    size_t source_len = 0;
    int i, statements;

    for (i = 1; i < argc; i++) {
        if (strcmp(argv[i], "--tokens") == 0) {
            show_tokens = 1;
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

    /* Phases 1+2: the parser pulls tokens from the lexer on demand. */
    lexer_begin(source, source_len);
    yyparse();
    lexer_end();
    free(source);

    statements = parser_statement_count();
    if (statements == 0 && diag_error_count() == 0)
        diag_error(DIAG_USAGE, 0, 0, "no SQL statements found in '%s'", path);

    printf("\nSummary: %d statement%s, %d error%s, %d warning%s -> %s\n",
           statements, statements == 1 ? "" : "s",
           diag_error_count(), diag_error_count() == 1 ? "" : "s",
           diag_warning_count(), diag_warning_count() == 1 ? "" : "s",
           diag_error_count() == 0 ? "VALID" : "INVALID");

    return (int)diag_first_category();
}
