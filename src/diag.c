/*
 * diag.c — prints diagnostics in one consistent format:
 *
 *   error[SEMANTIC] line 1, col 8: unknown column 'gpa'
 *     hint: available columns: id, name, age, cgpa, dept
 *   warning line 3, col 1: UPDATE without WHERE changes every row
 *
 * Diagnostics go to stderr; normal results go to stdout. stdout is flushed
 * first so the two streams stay in order when both are redirected.
 */
#include <stdarg.h>
#include <stdio.h>

#include "diag.h"

static int          error_count   = 0;
static int          warning_count = 0;
static DiagCategory first_error   = DIAG_NONE;
static int          muted         = 0;

const char *diag_category_name(DiagCategory cat)
{
    switch (cat) {
    case DIAG_LEXICAL:  return "LEXICAL";
    case DIAG_SYNTAX:   return "SYNTAX";
    case DIAG_SEMANTIC: return "SEMANTIC";
    case DIAG_USAGE:    return "USAGE";
    case DIAG_NONE:     break;
    }
    return "NONE";
}

static void print_location(int line, int col)
{
    if (line > 0 && col > 0)
        fprintf(stderr, " line %d, col %d", line, col);
    else if (line > 0)
        fprintf(stderr, " line %d", line);
}

void diag_error(DiagCategory cat, int line, int col, const char *fmt, ...)
{
    va_list ap;

    if (muted)
        return;
    error_count++;
    if (first_error == DIAG_NONE)
        first_error = cat;

    fflush(stdout);
    fprintf(stderr, "error[%s]", diag_category_name(cat));
    print_location(line, col);
    fputs(": ", stderr);
    va_start(ap, fmt);
    vfprintf(stderr, fmt, ap);
    va_end(ap);
    fputc('\n', stderr);
}

void diag_warning(int line, int col, const char *fmt, ...)
{
    va_list ap;

    if (muted)
        return;
    warning_count++;

    fflush(stdout);
    fputs("warning", stderr);
    print_location(line, col);
    fputs(": ", stderr);
    va_start(ap, fmt);
    vfprintf(stderr, fmt, ap);
    va_end(ap);
    fputc('\n', stderr);
}

void diag_hint(const char *fmt, ...)
{
    va_list ap;

    if (muted)
        return;
    fputs("  hint: ", stderr);
    va_start(ap, fmt);
    vfprintf(stderr, fmt, ap);
    va_end(ap);
    fputc('\n', stderr);
}

void diag_set_muted(int m) { muted = m; }

int          diag_error_count(void)    { return error_count; }
int          diag_warning_count(void)  { return warning_count; }
DiagCategory diag_first_category(void) { return first_error; }
