-- expect: 3 SEMANTIC
-- errors: 2
-- at: 6:26
-- contains: unknown column 'titel' in table 'courses'
-- contains: INSERT has 1 value but 2 target columns
INSERT INTO courses (id, titel) VALUES (1);
