-- expect: 0
-- contains: Summary: 3 statements (3 valid, 0 invalid)
-- contains: where   : (credits >= 3 AND title <> 'Lab')
-- Line breaks, tabs, comments inside a statement, and no spaces at all.
SELECT title, credits
FROM courses
WHERE credits >= 3   -- a comment inside a statement
  AND title <> 'Lab';
SELECT	grade	FROM	enrollments	WHERE	grade	=	'A';
select*from students where(age>18);
