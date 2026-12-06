-- expect: 3 SEMANTIC
-- errors: 1
-- at: 5:26
-- contains: column 'ID' appears more than once in the INSERT column list
INSERT INTO courses (id, ID) VALUES (1, 2);
