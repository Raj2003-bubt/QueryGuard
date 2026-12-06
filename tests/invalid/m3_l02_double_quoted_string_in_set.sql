-- expect: 1 LEXICAL
-- errors: 1
-- at: 6:28
-- contains: double-quoted text "CSE" is not supported
-- contains: hint: use single quotes for string literals
UPDATE students SET dept = "CSE" WHERE id = 1;
