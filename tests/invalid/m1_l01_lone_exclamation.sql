-- expect: 1 LEXICAL
-- errors: 1
-- at: 5:34
-- contains: invalid character '!'
SELECT * FROM students WHERE age ! 5;
