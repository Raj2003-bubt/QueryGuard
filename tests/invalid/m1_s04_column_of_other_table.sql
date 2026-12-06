-- expect: 3 SEMANTIC
-- errors: 1
-- at: 5:33
-- contains: 'grade' is a column of table 'enrollments', not 'students'
SELECT name FROM students WHERE grade = 'A';
