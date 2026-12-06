-- expect: 3 SEMANTIC
-- errors: 1
-- at: 6:15
-- contains: unknown table 'studnets'
-- contains: did you mean 'students'?
SELECT * FROM studnets;
