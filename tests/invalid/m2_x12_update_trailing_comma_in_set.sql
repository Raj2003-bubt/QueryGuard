-- expect: 2 SYNTAX
-- errors: 1
-- at: 5:31
-- contains: unexpected WHERE, expecting identifier
UPDATE students SET age = 20, WHERE id = 1;
