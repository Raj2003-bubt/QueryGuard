/*
 * semantic.h — semantic analysis of one parsed statement against the schema.
 *
 * Errors (make the statement invalid, exit code 3):
 *   S1  the table exists                                      (all statements)
 *   S2  every column exists in that table      (SELECT list, INSERT column list,
 *                                               SET targets, WHERE)
 *   S3  both sides of every comparison have compatible types (WHERE)
 *       (INTEGER/DECIMAL with each other, TEXT with TEXT)
 *   S4  a stored value fits its column (INSERT, SET):
 *       INTEGER <- integer; DECIMAL <- integer or decimal; TEXT <- 'string'
 *   S5  INSERT gives exactly one value per target column
 *   S6  a target column is not repeated (INSERT column list, SET list)
 * Warnings (do not make a statement invalid, exit code stays 0):
 *   W1  a column is selected more than once
 *   W2  a comparison between two constants (does not depend on any column)
 *   S7  UPDATE or DELETE without WHERE affects every row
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
