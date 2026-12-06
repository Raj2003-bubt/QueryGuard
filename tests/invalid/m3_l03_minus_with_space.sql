-- expect: 1 LEXICAL
-- errors: 1
-- at: 6:32
-- contains: invalid character '-'
-- The minus sign must touch the digits: '-5' is a number, '- 5' is not.
INSERT INTO courses VALUES (1, - 5, 3);
