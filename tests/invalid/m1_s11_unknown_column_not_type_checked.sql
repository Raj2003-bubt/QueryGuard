-- expect: 3 SEMANTIC
-- errors: 1
-- contains: unknown column 'salary' in table 'students'
-- contains: columns of 'students': id, name, age, cgpa, dept
-- An unknown column is reported once; its comparison is not type-checked as well.
SELECT * FROM students WHERE salary = 'high';
