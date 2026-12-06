-- expect: 2 SYNTAX
-- at: 5:27
-- contains: 'ORDER' is not part of QueryGuard's SQL subset
-- contains: unexpected identifier, expecting WHERE or ';'
SELECT name FROM students ORDER BY name;
