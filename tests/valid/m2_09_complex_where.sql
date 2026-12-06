-- expect: 0
-- warnings: 0
-- contains: where   : ((dept = 'CSE' OR dept = 'EEE') AND (NOT cgpa >= 2.5))
-- contains: checked : 3 comparisons, all types compatible
-- contains: where   : (credits < 2 OR (NOT (id >= 10 AND title <> 'Thesis')))
UPDATE students SET cgpa = 2.5 WHERE (dept = 'CSE' OR dept = 'EEE') AND NOT cgpa >= 2.5;
DELETE FROM courses WHERE credits < 2 OR NOT (id >= 10 AND title <> 'Thesis');
