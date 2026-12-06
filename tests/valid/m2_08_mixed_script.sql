-- expect: 0
-- warnings: 1
-- contains: [stmt 2] line 8: INSERT -> VALID
-- contains: [stmt 4] line 11: DELETE -> VALID
-- contains: warning line 12, col 1: UPDATE without WHERE affects every row of table 'courses'
-- contains: Summary: 5 statements (5 valid, 0 invalid), 0 errors, 1 warning -> VALID
SELECT name FROM students WHERE id = 1;
INSERT INTO enrollments (student_id, course_id, grade)
    VALUES (1, 3, 'A');
UPDATE enrollments SET grade = 'A+' WHERE student_id = 1 AND course_id = 3;
DELETE FROM enrollments WHERE grade = 'F';
update courses set credits = 3;  -- no WHERE: every row (warning)
