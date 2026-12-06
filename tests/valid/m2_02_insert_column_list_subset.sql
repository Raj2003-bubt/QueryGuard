-- expect: 0
-- warnings: 0
-- contains: values  : dept TEXT <- 'EEE', id INTEGER <- 2, name TEXT <- 'Karim'
-- contains: omitted : age, cgpa  (no value given)
-- A column list may name some of the columns, in any order.
INSERT INTO students (dept, id, name) VALUES ('EEE', 2, 'Karim');
