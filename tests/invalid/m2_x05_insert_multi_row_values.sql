-- expect: 2 SYNTAX
-- errors: 1
-- at: 6:40
-- contains: unexpected ',', expecting ';'
-- QueryGuard's INSERT takes exactly one row of values.
INSERT INTO courses VALUES (1, 'DB', 3), (2, 'OS', 3);
