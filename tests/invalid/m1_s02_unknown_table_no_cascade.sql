-- expect: 3 SEMANTIC
-- errors: 1
-- contains: unknown table 'teachers'
-- contains: defined tables: students, courses, enrollments
-- The unknown table is reported once; its columns are not reported as well.
SELECT salary, rank FROM teachers WHERE salary > 1000;
