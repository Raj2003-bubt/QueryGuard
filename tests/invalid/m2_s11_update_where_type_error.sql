-- expect: 3 SEMANTIC
-- errors: 1
-- at: 5:44
-- contains: cannot compare column 'title' (TEXT) with INTEGER literal 101
UPDATE courses SET credits = 3 WHERE title = 101;
