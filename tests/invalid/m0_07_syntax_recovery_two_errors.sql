-- expect: 2 SYNTAX
-- errors: 2
-- Error recovery: both bad statements are reported, the good one is still checked.
SELECT FROM students;
SELECT name FROM students;
SELECT name, FROM courses;
