-- expect: 2 SYNTAX
-- errors: 2
-- at: 7:20
-- contains: [stmt 3] line 8: DELETE -> VALID
-- contains: Summary: 5 statements (3 valid, 2 invalid), 2 errors, 0 warnings -> INVALID
INSERT INTO courses VALUES (1, 'DB', 3);
UPDATE courses SET = 4;
DELETE FROM courses WHERE id = 1;
INSERT courses VALUES (2, 'OS', 3);
SELECT * FROM courses;
