-- expect: 0
-- contains: where   : (age > -1 AND cgpa <> -0.5)
-- contains: where   : age > -1
SELECT * FROM students WHERE age > -1 AND cgpa <> -0.5;
SELECT * FROM courses WHERE credits >= 0 AND credits <= 007;
SELECT * FROM students WHERE age>-1;
