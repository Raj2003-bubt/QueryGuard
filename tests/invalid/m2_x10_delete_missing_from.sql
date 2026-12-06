-- expect: 2 SYNTAX
-- errors: 1
-- at: 5:8
-- contains: unexpected identifier, expecting FROM
DELETE students WHERE id = 1;
