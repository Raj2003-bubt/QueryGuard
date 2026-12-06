-- expect: 2 SYNTAX
-- errors: 1
-- at: 5:13
-- contains: unexpected SELECT, expecting identifier
INSERT INTO select VALUES (1);
