-- expect: 2 SYNTAX
-- errors: 1
-- at: 5:32
-- contains: unexpected VALUES
INSERT INTO courses (id, title VALUES (1, 'DB');
