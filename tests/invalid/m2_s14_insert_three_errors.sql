-- expect: 3 SEMANTIC
-- errors: 3
-- at: 6:34
-- contains: [stmt 1] line 6: INSERT -> INVALID (3 semantic errors)
-- contains: cannot store DECIMAL literal 20.5 in column 'age' (INTEGER)
INSERT INTO students (age, name, nme) VALUES (20.5, 7, 'x');
