-- expect: 3 SEMANTIC
-- errors: 1
-- at: 5:27
-- contains: cannot store string literal 'old' in column 'age' (INTEGER)
UPDATE students SET age = 'old' WHERE id = 1;
