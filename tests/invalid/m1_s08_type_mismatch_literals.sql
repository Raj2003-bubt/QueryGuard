-- expect: 3 SEMANTIC
-- errors: 2
-- warnings: 0
-- contains: cannot compare column 'dept' (TEXT) with DECIMAL literal 3.5
-- contains: cannot compare INTEGER literal 1 with string literal 'one' (TEXT)
SELECT * FROM students WHERE dept <> 3.5;
SELECT * FROM students WHERE 1 = 'one';
