-- expect: 0
-- contains: columns : name TEXT, dept TEXT
-- contains: table   : courses
-- Table and column names match the schema regardless of case;
-- the report shows the schema's spelling.
SELECT NAME, Dept FROM STUDENTS WHERE CGPA > 3.0;
select Title from Courses where Credits = 3;
