/*
 * diag.h — uniform diagnostics for every compiler phase.
 *
 * Every error carries a category (which phase found it) and, when known,
 * a source location. The category of the FIRST error becomes the program's
 * exit status, so the result is deterministic and easy to test.
 */
#ifndef QG_DIAG_H
#define QG_DIAG_H

/* The numeric values ARE the process exit codes. */
typedef enum {
    DIAG_NONE     = 0,  /* no error: input is valid           */
    DIAG_LEXICAL  = 1,  /* found by the Flex scanner           */
    DIAG_SYNTAX   = 2,  /* found by the Bison parser           */
    DIAG_SEMANTIC = 3,  /* found by the C semantic analyzer    */
    DIAG_USAGE    = 4   /* bad command line, unreadable input  */
} DiagCategory;

#if defined(__GNUC__)
#define QG_PRINTF(fmt_idx, first_arg) __attribute__((format(printf, fmt_idx, first_arg)))
#else
#define QG_PRINTF(fmt_idx, first_arg)
#endif

/* line/col <= 0 means "no source location". */
void diag_error(DiagCategory cat, int line, int col, const char *fmt, ...) QG_PRINTF(4, 5);
void diag_warning(int line, int col, const char *fmt, ...) QG_PRINTF(3, 4);
void diag_hint(const char *fmt, ...) QG_PRINTF(1, 2);

/* While muted, messages are not printed and not counted (used by --tokens). */
void diag_set_muted(int muted);

int          diag_error_count(void);
int          diag_warning_count(void);
DiagCategory diag_first_category(void);
const char  *diag_category_name(DiagCategory cat);

#endif /* QG_DIAG_H */
