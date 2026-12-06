/*
 * semantic.h — semantic analysis of one parsed statement against the schema.
 *
 * Checks performed in M1 (SELECT):
 *   S1  the table exists
 *   S2  every column (SELECT list and WHERE) exists in that table
 *   S3  both sides of every comparison have compatible types
 *       (INTEGER/DECIMAL with each other, TEXT with TEXT)
 * Warnings (do not make a statement invalid):
 *   W1  a column is selected more than once
 *   W2  a comparison between two constants (does not depend on any column)
 */
#ifndef QG_SEMANTIC_H
#define QG_SEMANTIC_H

#include <stdio.h>

#include "ast.h"

/* Reports every semantic error/warning in `s`; returns the number of errors. */
int  semantic_check(const Stmt *s);

/* Prints a short description of a statement that passed semantic_check(). */
void semantic_print_summary(FILE *out, const Stmt *s);

#endif /* QG_SEMANTIC_H */
