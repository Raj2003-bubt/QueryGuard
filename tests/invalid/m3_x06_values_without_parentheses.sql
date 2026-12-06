-- expect: 2 SYNTAX
-- errors: 1
-- at: 5:28
-- contains: unexpected integer literal, expecting '('
INSERT INTO courses VALUES 1, 'a', 2;
