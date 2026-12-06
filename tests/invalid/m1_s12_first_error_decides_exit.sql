-- expect: 3 SEMANTIC
-- errors: 2
-- contains: Summary: 3 statements (1 valid, 2 invalid)
-- First error is semantic (exit 3) although a later statement has a syntax error.
SELECT * FROM nowhere;
SELECT * FROM students WHERE;
SELECT id FROM courses;
