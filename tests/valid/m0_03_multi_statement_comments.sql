-- expect: 0
-- Several statements, comments, and statements split across lines.
SELECT id, name, age
  FROM students;   -- trailing comment

-- a full-line comment
SELECT title,
       credits
FROM courses;
