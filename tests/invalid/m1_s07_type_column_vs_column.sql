-- expect: 3 SEMANTIC
-- errors: 1
-- contains: cannot compare column 'name' (TEXT) with column 'cgpa' (DECIMAL)
SELECT id FROM students WHERE name = cgpa;
