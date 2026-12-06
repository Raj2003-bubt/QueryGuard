-- expect: 2 SYNTAX
-- contains: unexpected FROM, expecting identifier or '*'
-- Keywords are reserved and cannot be used as names.
SELECT from FROM students;
