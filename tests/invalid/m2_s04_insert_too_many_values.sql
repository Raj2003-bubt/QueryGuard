-- expect: 3 SEMANTIC
-- errors: 1
-- at: 6:33
-- contains: INSERT has 3 values but 2 target columns
-- contains: give exactly one value for each listed column
INSERT INTO courses (id, title) VALUES (1, 'DB', 3);
