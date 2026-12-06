-- expect: 2 SYNTAX
-- at: 4:38
-- contains: unexpected ';', expecting AND or OR or ')'
SELECT * FROM students WHERE (age > 5;
