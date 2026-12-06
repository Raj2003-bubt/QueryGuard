-- expect: 0
-- warnings: 0
-- contains: where   : (NOT (NOT age > 20))
-- contains: where   : grade <> 'A'
DELETE FROM students WHERE NOT NOT (age > 20);
UPDATE enrollments SET grade = 'B' WHERE grade != 'A';
