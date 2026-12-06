-- expect: 3 SEMANTIC
-- errors: 1
-- contains: cannot compare column 'age' (INTEGER) with string literal '20' (TEXT)
-- contains: hint: INTEGER/DECIMAL compare with numbers (no quotes)
SELECT id FROM students WHERE age > '20';
