-- expect: 0
-- warnings: 0
-- contains: [stmt 1] line 6: UPDATE -> VALID
-- contains: set     : cgpa DECIMAL <- 3.9, dept TEXT <- 'EEE', age INTEGER <- 22
-- contains: where   : id = 1
UPDATE students SET cgpa = 3.9, dept = 'EEE', age = 22 WHERE id = 1;
