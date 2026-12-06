-- expect: 1 LEXICAL
-- errors: 1
-- A non-ASCII (Bangla) letter outside quotes is ONE lexical error, not one per UTF-8 byte.
SELECT ক FROM students;
