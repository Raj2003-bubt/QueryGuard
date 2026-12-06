-- expect: 3 SEMANTIC
-- errors: 1
-- at: 5:21
-- contains: did you mean 'cgpa'?
UPDATE students SET gpa = 3.5 WHERE id = 1;
