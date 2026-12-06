-- expect: 0
-- contains: where   : (age > 20 OR (dept = 'CSE' AND cgpa >= 3.5))
-- contains: where   : ((age > 20 OR dept = 'CSE') AND cgpa >= 3.5)
-- contains: where   : ((NOT age < 18) AND (NOT dept = 'EEE'))
-- contains: where   : ((age > 1 AND age < 9) AND id > 0)
-- contains: where   : ((id = 1 OR id = 2) OR id = 3)
-- contains: where   : (NOT (age < 18 OR age > 30))
-- AND binds tighter than OR; NOT binds tightest; AND/OR group left-to-right.
SELECT name FROM students WHERE age > 20 OR dept = 'CSE' AND cgpa >= 3.5;
SELECT name FROM students WHERE (age > 20 OR dept = 'CSE') AND cgpa >= 3.5;
SELECT name FROM students WHERE NOT age < 18 AND NOT dept = 'EEE';
SELECT name FROM students WHERE age > 1 AND age < 9 AND id > 0;
SELECT name FROM students WHERE id = 1 OR id = 2 OR id = 3;
SELECT name FROM students WHERE NOT (age < 18 OR age > 30);
