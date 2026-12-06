-- expect: 0
-- contains: where   : name = 'O''Brien'
-- contains: where   : name = 'ঢাকা'
-- contains: Summary: 5 statements (5 valid, 0 invalid)
-- Strings: plain, escaped quote, non-ASCII (Bangla) content, empty, ordering comparison.
SELECT id FROM students WHERE dept = 'CSE';
SELECT id FROM students WHERE name = 'O''Brien';
SELECT id FROM students WHERE name = 'ঢাকা';
SELECT id FROM students WHERE name = '';
SELECT id FROM students WHERE name < 'M';
