-- QueryGuard demo: valid statements.
-- Run:  ./queryguard examples/demo_valid.sql      (expected exit status 0)
-- Every statement below passes the lexical, syntax and semantic checks.

-- 1. SELECT every column
SELECT * FROM students;

-- 2. SELECT specific columns
SELECT name, cgpa FROM students;

-- 3. SELECT with WHERE (AND, a DECIMAL and a TEXT comparison)
SELECT name, dept FROM students WHERE cgpa >= 3.5 AND dept = 'CSE';

-- 4. WHERE with OR, NOT and parentheses
SELECT title FROM courses WHERE credits > 2 OR NOT (id = 1);

-- 5. INSERT with a column list
INSERT INTO students (id, name, age, cgpa, dept) VALUES (7, 'Rahim', 21, 3.75, 'CSE');

-- 6. INSERT without a column list (values fill all columns in schema order)
INSERT INTO courses VALUES (5, 'Compilers', 3);

-- 7. UPDATE two columns of the rows chosen by WHERE
UPDATE students SET cgpa = 3.9, dept = 'EEE' WHERE id = 7;

-- 8. DELETE the rows chosen by WHERE
DELETE FROM enrollments WHERE grade = 'F';
