-- expect: 3 SEMANTIC
-- errors: 2
-- at: 6:32
-- contains: Summary: 3 statements (1 valid, 2 invalid), 2 errors, 0 warnings -> INVALID
-- The first error (semantic, line 6) decides the exit code, not the later syntax error.
DELETE FROM students WHERE age = 'x';
INSERT INTO courses VALUES (1, 'DB', 3);
UPDATE courses SET credits = WHERE id = 1;
