-- expect: 0
-- warnings: 0
-- contains: values  : id INTEGER <- 3, name TEXT <- 'Nadia'
-- contains: omitted : age, cgpa, dept  (no value given)
-- contains: set     : credits INTEGER <- 2
-- Keywords, table names and column names are case-insensitive.
insert into STUDENTS (ID, Name) values (3, 'Nadia');
Update Courses Set CREDITS = 2 Where Id = 1;
delete From ENROLLMENTS where GRADE = 'F';
