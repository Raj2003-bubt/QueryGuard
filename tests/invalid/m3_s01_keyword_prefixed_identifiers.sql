-- expect: 3 SEMANTIC
-- errors: 2
-- at: 6:28
-- contains: unknown column 'fromage' in table 'students'
-- Longest match: 'fromage' and 'setting' are identifiers, not FROM / SET followed by more text.
DELETE FROM students WHERE fromage = 1;
UPDATE students SET setting = 1 WHERE id = 1;
