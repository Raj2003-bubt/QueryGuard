-- expect: 0
-- contains: where   : 20 < age
-- contains: where   : 'CSE' = dept
SELECT name FROM students WHERE 20 < age;
SELECT name FROM students WHERE 'CSE' = dept;
