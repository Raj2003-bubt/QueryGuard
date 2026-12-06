-- expect: 3 SEMANTIC
-- errors: 1
-- at: 6:13
-- contains: unknown table 'studnets'
-- contains: hint: did you mean 'students'?
INSERT INTO studnets VALUES (1);
