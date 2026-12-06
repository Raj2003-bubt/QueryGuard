-- expect: 3 SEMANTIC
-- errors: 1
-- warnings: 0
-- at: 7:13
-- contains: unknown table 'course'
-- contains: did you mean 'courses'?
DELETE FROM course WHERE nosuch = 1;
