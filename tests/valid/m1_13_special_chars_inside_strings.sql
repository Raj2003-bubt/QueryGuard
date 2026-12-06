-- expect: 0
-- contains: where   : name = 'a@b#c; -- not a comment'
-- Inside a string, '@', '#', ';' and '--' are ordinary characters.
SELECT id FROM students WHERE name = 'a@b#c; -- not a comment';
