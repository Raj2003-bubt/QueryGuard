-- expect: 1 LEXICAL
-- errors: 1
-- contains: invalid character '#'
-- contains: Summary: 2 statements (1 valid, 1 invalid)
SELECT * FROM students WHERE age > 2#;
SELECT name FROM students WHERE age > 2;
