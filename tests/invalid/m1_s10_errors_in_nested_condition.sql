-- expect: 3 SEMANTIC
-- errors: 2
-- contains: cannot compare column 'name' (TEXT) with DECIMAL literal 3.5
-- contains: cannot compare column 'dept' (TEXT) with INTEGER literal 1
SELECT * FROM students WHERE (age > 20 AND name > 3.5) OR NOT (dept = 1);
