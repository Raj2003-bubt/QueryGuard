-- expect: 0
-- contains: Summary: 7 statements (7 valid, 0 invalid)
-- contains: where   : age <> 20
-- '!=' is accepted as a synonym of '<>' and shown as '<>'.
SELECT * FROM students WHERE age = 20;
SELECT * FROM students WHERE age <> 20;
SELECT * FROM students WHERE age != 20;
SELECT * FROM students WHERE age < 20;
SELECT * FROM students WHERE age > 20;
SELECT * FROM students WHERE age <= 20;
SELECT * FROM students WHERE age >= 20;
