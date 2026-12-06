-- expect: 2 SYNTAX
-- errors: 1
-- at: 8:1
-- contains: unexpected end of file, expecting WHERE or ';'
-- contains: Summary: 2 statements (1 valid, 1 invalid), 1 error, 0 warnings -> INVALID
SELECT name FROM students;
SELECT title FROM courses
