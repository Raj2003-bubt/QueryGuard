-- expect: 1 LEXICAL
-- errors: 1
-- at: 6:30
-- contains: invalid character '+'
-- contains: Summary: 2 statements (1 valid, 1 invalid)
UPDATE students SET age = 20 + 1;
DELETE FROM students WHERE age > 30;
