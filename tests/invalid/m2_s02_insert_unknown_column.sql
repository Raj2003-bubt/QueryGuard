-- expect: 3 SEMANTIC
-- errors: 1
-- at: 6:27
-- contains: unknown column 'nme' in table 'students'
-- contains: did you mean 'name'?
INSERT INTO students (id, nme) VALUES (1, 'x');
