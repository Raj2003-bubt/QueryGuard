-- expect: 1 LEXICAL
-- errors: 1
-- at: 5:38
-- contains: invalid character '.'
SELECT * FROM students WHERE cgpa > 3.;
