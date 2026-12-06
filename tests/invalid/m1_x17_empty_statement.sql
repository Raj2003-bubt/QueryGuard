-- expect: 2 SYNTAX
-- errors: 1
-- contains: Summary: 2 statements (1 valid, 1 invalid)
-- An empty statement (a lone ';') is not part of the language.
SELECT * FROM students;;
