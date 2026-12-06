-- expect: 3 SEMANTIC
-- errors: 1
-- at: 6:14
-- contains: unknown column 'gpa' in table 'students'
-- contains: did you mean 'cgpa'?
SELECT name, gpa FROM students;
