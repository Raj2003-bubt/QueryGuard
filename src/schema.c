/*
 * schema.c — predefined tables and columns, plus name look-up helpers.
 *
 * To add a table: add a ColumnDef array and one line to `tables` below.
 */
#include <ctype.h>
#include <string.h>

#include "schema.h"

/* ---------------- the schema ---------------- */

static const ColumnDef students_columns[] = {
    { "id",   TYPE_INTEGER },
    { "name", TYPE_TEXT    },
    { "age",  TYPE_INTEGER },
    { "cgpa", TYPE_DECIMAL },
    { "dept", TYPE_TEXT    },
};

static const ColumnDef courses_columns[] = {
    { "id",      TYPE_INTEGER },
    { "title",   TYPE_TEXT    },
    { "credits", TYPE_INTEGER },
};

static const ColumnDef enrollments_columns[] = {
    { "student_id", TYPE_INTEGER },
    { "course_id",  TYPE_INTEGER },
    { "grade",      TYPE_TEXT    },
};

#define COUNT_OF(a) ((int)(sizeof(a) / sizeof((a)[0])))

static const TableDef tables[] = {
    { "students",    students_columns,    COUNT_OF(students_columns)    },
    { "courses",     courses_columns,     COUNT_OF(courses_columns)     },
    { "enrollments", enrollments_columns, COUNT_OF(enrollments_columns) },
};

/* ---------------- look-ups ---------------- */

int names_equal(const char *a, const char *b)
{
    while (*a != '\0' && *b != '\0') {
        if (tolower((unsigned char)*a) != tolower((unsigned char)*b))
            return 0;
        a++;
        b++;
    }
    return *a == *b;   /* both strings ended together */
}

int schema_table_count(void) { return COUNT_OF(tables); }

const TableDef *schema_table_at(int index)
{
    return (index >= 0 && index < COUNT_OF(tables)) ? &tables[index] : NULL;
}

const TableDef *schema_find_table(const char *name)
{
    int i;

    for (i = 0; i < COUNT_OF(tables); i++)
        if (names_equal(tables[i].name, name))
            return &tables[i];
    return NULL;
}

const ColumnDef *schema_find_column(const TableDef *table, const char *name)
{
    int i;

    for (i = 0; i < table->column_count; i++)
        if (names_equal(table->columns[i].name, name))
            return &table->columns[i];
    return NULL;
}

const char *data_type_name(DataType type)
{
    switch (type) {
    case TYPE_INTEGER: return "INTEGER";
    case TYPE_DECIMAL: return "DECIMAL";
    case TYPE_TEXT:    return "TEXT";
    }
    return "?";
}

int data_type_is_numeric(DataType type)
{
    return type == TYPE_INTEGER || type == TYPE_DECIMAL;
}

/* ---------------- "did you mean ...?" ---------------- */

#define SUGGEST_MAX_LEN 64   /* longer names are never suggested */

/* Levenshtein edit distance (insert/delete/replace = 1), case-insensitive. */
static int edit_distance(const char *a, const char *b)
{
    int row[SUGGEST_MAX_LEN + 1];
    int la = (int)strlen(a), lb = (int)strlen(b);
    int i, j;

    if (la > SUGGEST_MAX_LEN || lb > SUGGEST_MAX_LEN)
        return SUGGEST_MAX_LEN;
    for (j = 0; j <= lb; j++)
        row[j] = j;
    for (i = 1; i <= la; i++) {
        int diag = row[0];   /* value of row[i-1][j-1] */

        row[0] = i;
        for (j = 1; j <= lb; j++) {
            int up = row[j];
            int cost = tolower((unsigned char)a[i - 1]) != tolower((unsigned char)b[j - 1]);
            int best = diag + cost;                       /* replace */

            if (row[j] + 1 < best)     best = row[j] + 1;     /* delete */
            if (row[j - 1] + 1 < best) best = row[j - 1] + 1; /* insert */
            row[j] = best;
            diag = up;
        }
    }
    return row[lb];
}

/* A suggestion is offered only for small typos: distance <= 2 and < name length. */
static int is_close(const char *typed, const char *candidate, int *best)
{
    int d = edit_distance(typed, candidate);

    if (d <= 2 && d < (int)strlen(typed) && d < *best) {
        *best = d;
        return 1;
    }
    return 0;
}

const char *schema_suggest_table(const char *name)
{
    const char *found = NULL;
    int best = 3, i;

    for (i = 0; i < COUNT_OF(tables); i++)
        if (is_close(name, tables[i].name, &best))
            found = tables[i].name;
    return found;
}

const char *schema_suggest_column(const TableDef *table, const char *name)
{
    const char *found = NULL;
    int best = 3, i;

    for (i = 0; i < table->column_count; i++)
        if (is_close(name, table->columns[i].name, &best))
            found = table->columns[i].name;
    return found;
}

/* ---------------- --schema ---------------- */

void schema_print(FILE *out)
{
    int t, c;

    fputs("Predefined schema (read-only):\n", out);
    for (t = 0; t < COUNT_OF(tables); t++) {
        fprintf(out, "  %s(", tables[t].name);
        for (c = 0; c < tables[t].column_count; c++)
            fprintf(out, "%s%s %s", c > 0 ? ", " : "",
                    tables[t].columns[c].name, data_type_name(tables[t].columns[c].type));
        fputs(")\n", out);
    }
}
