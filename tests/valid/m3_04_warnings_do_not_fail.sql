-- expect: 0
-- errors: 0
-- warnings: 3
-- contains: Summary: 3 statements (3 valid, 0 invalid), 0 errors, 3 warnings -> VALID
-- contains: condition 1 = 1 compares two constants
-- Three different warnings (constant condition, no WHERE, column twice); the exit code stays 0.
DELETE FROM students WHERE 1 = 1;
UPDATE courses SET credits = 3;
SELECT id, ID FROM courses;
