-- expect: 2 SYNTAX
-- errors: 1
-- at: 5:29
-- contains: unexpected identifier, expecting integer literal or decimal literal or string literal
INSERT INTO courses VALUES (id, 'DB', 3);
