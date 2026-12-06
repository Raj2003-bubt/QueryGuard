-- expect: 2 SYNTAX
-- errors: 3
-- at: 7:8
-- contains: Summary: 5 statements (2 valid, 3 invalid), 3 errors, 0 warnings -> INVALID
-- contains: [stmt 5] line 11: SELECT -> VALID
-- Three different statement types fail; the parser recovers after each ';'.
INSERT courses VALUES (1, 'a', 2);
UPDATE courses SET credits = 4 WHERE id = 1;
UPDATE courses credits = 4;
DELETE students;
SELECT * FROM courses;
