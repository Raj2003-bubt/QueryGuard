-- expect: 3 SEMANTIC
-- errors: 1
-- warnings: 0
-- at: 6:29
-- contains: cannot compare INTEGER literal 1 with string literal 'a' (TEXT)
DELETE FROM courses WHERE 1 = 'a';
