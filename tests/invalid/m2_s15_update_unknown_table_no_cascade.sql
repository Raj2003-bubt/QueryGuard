-- expect: 3 SEMANTIC
-- errors: 1
-- at: 6:8
-- contains: unknown table 'teachers'
-- contains: defined tables: students, courses, enrollments
UPDATE teachers SET salary = 'x', rank = 1 WHERE salary > 5;
