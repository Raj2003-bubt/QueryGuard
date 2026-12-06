-- expect: 3 SEMANTIC
-- errors: 1
-- at: 6:22
-- contains: INSERT has 2 values but 5 target columns
-- contains: without a column list, VALUES must give all 5 columns of 'students' in order: id, name, age, cgpa, dept
INSERT INTO students VALUES (1, 'A');
