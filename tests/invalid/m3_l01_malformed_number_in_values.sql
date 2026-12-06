-- expect: 1 LEXICAL
-- errors: 1
-- at: 5:29
-- contains: malformed number '12abc'
INSERT INTO courses VALUES (12abc, 'x', 3);
