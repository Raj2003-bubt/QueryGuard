-- expect: 0
-- warnings: 1
-- contains: column 'NAME' is selected more than once
-- Selecting a column twice is legal SQL, so it is only a warning.
SELECT name, age, NAME FROM students;
