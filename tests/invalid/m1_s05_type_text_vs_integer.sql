-- expect: 3 SEMANTIC
-- errors: 1
-- at: 5:36
-- contains: cannot compare column 'name' (TEXT) with INTEGER literal 5
SELECT id FROM students WHERE name = 5;
