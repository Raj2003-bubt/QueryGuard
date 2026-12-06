-- expect: 2 SYNTAX
-- errors: 1
-- at: 5:42
-- contains: unexpected '(', expecting VALUES
INSERT INTO courses (id, title, credits) (1, 'DB', 3);
