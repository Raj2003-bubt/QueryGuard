-- expect: 2 SYNTAX
-- errors: 1
-- at: 8:1
-- contains: unexpected end of file
-- contains: [stmt 1] line 6: DELETE -> VALID
DELETE FROM students WHERE id = 1;
UPDATE students SET age = 21 WHERE id = 1
