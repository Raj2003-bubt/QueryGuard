-- expect: 0
-- warnings: 0
-- contains: values  : id INTEGER <- -1, name TEXT <- 'O''Brien', age INTEGER <- 0, cgpa DECIMAL <- 4, dept TEXT <- ''
-- contains: values  : id INTEGER <- 5, title TEXT <- 'a; b -- c', credits INTEGER <- 007
-- A DECIMAL column accepts a whole number; '' inside a string is one quote;
-- negative numbers and the empty string are ordinary literals.
INSERT INTO students VALUES (-1, 'O''Brien', 0, 4, '');
INSERT INTO courses VALUES (5, 'a; b -- c', 007);
