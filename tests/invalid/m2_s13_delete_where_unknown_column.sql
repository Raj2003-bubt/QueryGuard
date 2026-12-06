-- expect: 3 SEMANTIC
-- errors: 1
-- at: 5:31
-- contains: did you mean 'grade'?
DELETE FROM enrollments WHERE grad = 'F';
