-- expect: 2 SYNTAX
-- errors: 1
-- at: 5:22
-- contains: unexpected ')', expecting identifier
INSERT INTO courses () VALUES (1, 'a', 2);
