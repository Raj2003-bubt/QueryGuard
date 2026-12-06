-- expect: 2 SYNTAX
-- errors: 1
-- at: 6:28
-- contains: unexpected identifier, expecting integer literal or decimal literal or string literal
-- contains: 'NULL' is not part of QueryGuard's SQL subset
UPDATE students SET dept = NULL WHERE id = 1;
