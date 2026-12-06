-- expect: 3 SEMANTIC
-- errors: 1
-- warnings: 1
-- at: 7:28
-- contains: cannot store string literal 'high' in column 'cgpa' (DECIMAL)
-- contains: UPDATE without WHERE affects every row of table 'students'
UPDATE students SET cgpa = 'high';
