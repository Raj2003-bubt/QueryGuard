-- expect: 2 SYNTAX
-- errors: 1
-- at: 6:28
-- contains: unexpected identifier
-- SET takes a literal value only: no column copies or arithmetic.
UPDATE students SET cgpa = age;
