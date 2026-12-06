-- expect: 2 SYNTAX
-- at: 4:39
-- contains: unexpected '<', expecting AND or OR or ';'
SELECT * FROM students WHERE 18 < age < 25;
