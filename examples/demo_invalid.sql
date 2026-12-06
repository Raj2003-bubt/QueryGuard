-- QueryGuard demo: one mistake per statement (plus two warnings at the end).
-- Run:  ./queryguard examples/demo_invalid.sql    (expected exit status 1)
-- The FIRST error is lexical, so the exit status is 1. QueryGuard does not stop
-- at the first error: it recovers at each ';' and checks every statement.

-- 1. LEXICAL: '&' is not a character of the language (write AND)
SELECT name FROM students WHERE age > 20 & cgpa > 3.0;

-- 2. SYNTAX: the table name is missing after FROM
SELECT name FROM WHERE age > 20;

-- 3. SEMANTIC: unknown table (typo for students)
SELECT * FROM student;

-- 4. SEMANTIC: unknown column (typo for cgpa)
SELECT name, gpa FROM students;

-- 5. SEMANTIC: type mismatch, dept is TEXT
SELECT name FROM students WHERE dept = 3;

-- 6. SEMANTIC: INSERT gives 2 values, courses has 3 columns
INSERT INTO courses VALUES (5, 'Compilers');

-- 7. SEMANTIC: '7' is a string, id is INTEGER
INSERT INTO students (id, name) VALUES ('7', 'Rahim');

-- 8. WARNING only: UPDATE without WHERE changes every row (the statement is still valid)
UPDATE students SET cgpa = 4.0;

-- 9. WARNING only: DELETE without WHERE deletes every row (the statement is still valid)
DELETE FROM enrollments;

-- 10. SYNTAX: missing ';' at the end of the script
SELECT title FROM courses
