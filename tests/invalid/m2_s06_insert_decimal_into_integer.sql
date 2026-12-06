-- expect: 3 SEMANTIC
-- errors: 1
-- at: 6:38
-- contains: cannot store DECIMAL literal 3.5 in column 'credits' (INTEGER)
-- contains: hint: INTEGER columns take whole numbers without quotes
INSERT INTO courses VALUES (1, 'DB', 3.5);
