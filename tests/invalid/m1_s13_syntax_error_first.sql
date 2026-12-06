-- expect: 2 SYNTAX
-- errors: 2
-- First error is a syntax error (exit 2) although a later statement is semantically wrong.
SELECT * FROM students WHERE age >;
SELECT * FROM nowhere;
