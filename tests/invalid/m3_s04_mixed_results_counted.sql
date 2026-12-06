-- expect: 3 SEMANTIC
-- errors: 2
-- warnings: 1
-- at: 6:33
-- contains: Summary: 4 statements (2 valid, 2 invalid), 2 errors, 1 warning -> INVALID
INSERT INTO enrollments (grade, GRADE) VALUES ('A', 'B');
DELETE FROM enrollments;
UPDATE enrollments SET grade = 'C' WHERE student_id = 1;
INSERT INTO enrollments VALUES (1, 2, 3);
