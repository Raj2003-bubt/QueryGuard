-- expect: 2 SYNTAX
-- contains: 'JOIN' is not part of QueryGuard's SQL subset
SELECT * FROM students JOIN enrollments;
