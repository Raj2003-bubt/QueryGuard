-- expect: 0
-- errors: 0
-- warnings: 1
-- contains: warning line 7, col 1: UPDATE without WHERE affects every row of table 'courses'
-- contains: where   : (none) - every row is affected
-- Legal SQL, so only a warning: the exit code stays 0.
UPDATE courses SET credits = 4;
