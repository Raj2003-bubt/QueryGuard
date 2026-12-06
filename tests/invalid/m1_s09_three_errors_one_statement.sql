-- expect: 3 SEMANTIC
-- errors: 3
-- contains: [stmt 1] line 5: SELECT -> INVALID (3 semantic errors)
-- Every independent mistake in one statement is reported.
SELECT gpa, title FROM students WHERE dept = 3;
