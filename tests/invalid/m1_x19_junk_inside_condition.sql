-- expect: 2 SYNTAX
-- contains: unexpected identifier
SELECT name FROM students WHERE age > 5 garbage;
