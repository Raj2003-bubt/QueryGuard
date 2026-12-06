-- expect: 0
-- contains: where   : age > 20
-- contains: columns : name TEXT, age INTEGER
-- contains: checked : 1 comparison, all types compatible
SELECT name, age FROM students WHERE age > 20;
