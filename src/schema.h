/*
 * schema.h — the predefined database schema (QueryGuard's symbol table).
 *
 * QueryGuard never connects to a database. Instead it knows a fixed set of
 * tables and typed columns, compiled into the program. The semantic analyzer
 * looks names up here, exactly like a compiler looks identifiers up in its
 * symbol table. All look-ups are case-insensitive, like SQL.
 */
#ifndef QG_SCHEMA_H
#define QG_SCHEMA_H

#include <stdio.h>

typedef enum {
    TYPE_INTEGER,   /* whole numbers         */
    TYPE_DECIMAL,   /* numbers with fraction */
    TYPE_TEXT       /* character strings     */
} DataType;

typedef struct {
    const char *name;
    DataType    type;
} ColumnDef;

typedef struct {
    const char      *name;
    const ColumnDef *columns;
    int              column_count;
} TableDef;

/* Look-ups return NULL when the name is not defined. */
const TableDef  *schema_find_table(const char *name);
const ColumnDef *schema_find_column(const TableDef *table, const char *name);

int              schema_table_count(void);
const TableDef  *schema_table_at(int index);

const char      *data_type_name(DataType type);   /* "INTEGER", "DECIMAL", "TEXT" */
int              data_type_is_numeric(DataType type);

/* Case-insensitive name comparison (ASCII); returns 1 when equal. */
int              names_equal(const char *a, const char *b);

/* Closest defined name within a small edit distance, for "did you mean" hints. */
const char      *schema_suggest_table(const char *name);
const char      *schema_suggest_column(const TableDef *table, const char *name);

void             schema_print(FILE *out);         /* --schema */

#endif /* QG_SCHEMA_H */
