-- expect: 2 SYNTAX
-- errors: 1
-- at: 5:21
-- contains: unexpected WHERE, expecting identifier
UPDATE students SET WHERE id = 1;
