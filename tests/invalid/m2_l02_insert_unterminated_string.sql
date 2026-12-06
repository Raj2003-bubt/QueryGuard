-- expect: 1 LEXICAL
-- errors: 1
-- at: 6:32
-- contains: unterminated string literal
-- contains: Summary: 2 statements (1 valid, 1 invalid)
INSERT INTO courses VALUES (9, 'Compilers, 3);
INSERT INTO courses VALUES (9, 'Compilers', 3);
