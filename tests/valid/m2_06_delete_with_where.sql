-- expect: 0
-- warnings: 0
-- contains: [stmt 1] line 6: DELETE -> VALID
-- contains: where   : (grade = 'F' OR course_id = 3)
-- contains: checked : 2 comparisons, all types compatible
DELETE FROM enrollments WHERE grade = 'F' OR course_id = 3;
