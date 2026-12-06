-- expect: 1 LEXICAL
-- errors: 3
-- at: 6:31
-- contains: Summary: 4 statements (1 valid, 3 invalid), 3 errors, 0 warnings -> INVALID
-- One lexical error per bad statement; each statement is recovered at its ';'.
DELETE FROM students WHERE id # 1;
INSERT INTO courses VALUES (1, 'a', 2);
UPDATE courses SET credits = 4 WHERE id @ 1;
SELECT name FROM students WHERE dept = "EEE";
