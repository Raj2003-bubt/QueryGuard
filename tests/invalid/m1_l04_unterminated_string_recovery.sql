-- expect: 1 LEXICAL
-- errors: 1
-- at: 6:37
-- contains: unterminated string literal
-- contains: Summary: 2 statements (1 valid, 1 invalid)
SELECT * FROM students WHERE name = 'Rahim;
SELECT id FROM courses WHERE credits > 2;
