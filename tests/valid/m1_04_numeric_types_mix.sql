-- expect: 0
-- contains: Summary: 4 statements (4 valid, 0 invalid)
-- INTEGER and DECIMAL are both numeric, so they may be compared with each other.
SELECT name FROM students WHERE cgpa >= 3;
SELECT name FROM students WHERE age = 20.0;
SELECT name FROM students WHERE age < cgpa;
SELECT student_id FROM enrollments WHERE student_id = course_id;
