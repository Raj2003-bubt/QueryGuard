-- expect: 0
-- warnings: 1
-- contains: warning line 5, col 1: DELETE without WHERE affects every row of table 'students'
-- contains: hint: add a WHERE condition to limit which rows are deleted
DELETE FROM students;
