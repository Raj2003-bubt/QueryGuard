-- expect: 0
-- warnings: 0
-- contains: values  : id INTEGER <- 1, title TEXT <- '''', credits INTEGER <- 0
-- contains: set     : name TEXT <- 'রহিম'
-- '''' is a string holding one quote; non-ASCII text is allowed inside strings.
INSERT INTO courses VALUES (1, '''', 0);
UPDATE students SET name = 'রহিম' WHERE id = 1;
