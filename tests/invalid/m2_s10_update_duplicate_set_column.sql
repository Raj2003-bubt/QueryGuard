-- expect: 3 SEMANTIC
-- errors: 1
-- at: 5:31
-- contains: column 'AGE' is assigned more than once in SET
UPDATE students SET age = 20, AGE = 21 WHERE id = 1;
