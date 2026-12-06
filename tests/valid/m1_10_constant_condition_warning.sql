-- expect: 0
-- warnings: 2
-- contains: condition 1 = 1 compares two constants
SELECT * FROM students WHERE 1 = 1;
SELECT * FROM courses WHERE 'a' <> 'b' AND credits > 2;
