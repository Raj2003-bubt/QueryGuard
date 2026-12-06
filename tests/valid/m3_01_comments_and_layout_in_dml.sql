-- expect: 0
-- warnings: 0
-- contains: [stmt 1] line 6: INSERT -> VALID
-- contains: [stmt 3] line 10: DELETE -> VALID
-- Comments and line breaks may appear between any two tokens; two statements may share a line.
INSERT INTO -- target table
    courses (id, title)   -- two of the three columns
    VALUES (7,
            'Compilers');
UPDATE courses SET title = 'Compiler Design' WHERE id = 7; DELETE FROM courses WHERE id = 8;
