-- expect: 3 SEMANTIC
-- errors: 2
-- at: 6:33
-- contains: cannot store string literal '7' in column 'student_id' (INTEGER)
-- contains: cannot store INTEGER literal 5 in column 'grade' (TEXT)
INSERT INTO enrollments VALUES ('7', 2, 5);
