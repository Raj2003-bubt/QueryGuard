-- expect: 0
-- warnings: 0
-- contains: [stmt 1] line 5: INSERT -> VALID
-- contains: values  : id INTEGER <- 1, name TEXT <- 'Rahim', age INTEGER <- 21, cgpa DECIMAL <- 3.75, dept TEXT <- 'CSE'
INSERT INTO students VALUES (1, 'Rahim', 21, 3.75, 'CSE');
