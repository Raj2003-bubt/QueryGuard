# QueryGuard — Hands-on Exercises (after M2)

Each member does **their own** exercise, then explains it to the other two. Work on a throw-away
branch so the verified code stays safe:

```bash
git switch -c exercise-<yourname>      # start
make && make test                      # after your change
git switch main && git branch -D exercise-<yourname>   # discard when done
```
Run commands inside WSL Ubuntu from the project folder. Time: about 20–30 minutes each.

---

## Member A — Lexical analysis (`src/lexer.l`)

**Task: add `LIMIT` as a keyword token.**
1. In `lexer.l`, add a rule `LIMIT { return LIMIT; }` next to the other keywords.
2. In `parser.y`, add `%token LIMIT "LIMIT"` to the keyword list.
3. In `lexer.l`, add `case LIMIT:` to `lexer_token_category()` (KEYWORD) and `lexer_token_name()`.
4. `make`, then run: `echo "SELECT * FROM students LIMIT 5;" | ./queryguard --tokens`

**Observe:** before your change `LIMIT` was an IDENTIFIER; now it is a KEYWORD, and the syntax
error says `unexpected LIMIT` (the grammar does not use it yet).

**Be ready to explain:**
* Why must keyword rules come *before* the identifier rule? (Flex: longest match, then first rule wins a tie.)
* What does `%option caseless` do? Why is `select` the same token as `SELECT`?
* How does `YY_USER_ACTION` give every token a line and column?
* Why is `12abc` a lexical error but `12 abc` is not?

---

## Member B — Syntax analysis (`src/parser.y`)

**Task: see why the precedence declarations are needed.**
1. Comment out the three lines `%left OR`, `%left AND`, `%precedence NOT`.
2. Run `make`. **Observe:** the build stops with `shift/reduce conflicts: 6 found, 0 expected`
   — `%expect 0` turns any conflict into a build error.
3. Open `build/parser.output` and search for `conflicts:` (three states have 2 each). In one of
   them the parser has read `condition AND condition` and sees `OR`: should it reduce the AND
   first, or shift the OR? For example inputs, run
   `bison -Wcounterexamples -o /tmp/p.c src/parser.y`.
4. Restore the three lines, `make`, then run:
   `echo "SELECT * FROM students WHERE age > 1 OR age < 2 AND id = 3;" | ./queryguard --ast`
5. Draw the tree on paper **first**, then compare with the `--ast` output.

**Be ready to explain:**
* What is a shift/reduce conflict? How do `%left` and `%precedence` resolve it?
* Why does `a OR b AND c` become `(a OR (b AND c))`?
* What does the `error ';'` rule do, and why does the parser continue after a bad statement?
* What is `%destructor` for? (Hint: memory of tokens thrown away during error recovery.)
* M2: `opt_column_list` can be empty. After `INSERT INTO students`, how does the parser decide with
  one token of lookahead whether a column list follows? (Look at the state in `build/parser.output`.)
* M2: why does `UPDATE students SET cgpa = age;` give a *syntax* error and not a semantic one?

---

## Member C — Semantic analysis and testing (`src/schema.c`, `src/semantic.c`, `tests/`)

**Task: add a table to the schema and test it.**
1. In `schema.c`, add `departments(id INTEGER, name TEXT, budget DECIMAL)`
   (a new `ColumnDef` array plus one line in `tables[]`).
2. `make`, then `./queryguard --schema` — the new table must appear.
3. Create `tests/valid/ex_departments_ok.sql`:
   ```sql
   -- expect: 0
   SELECT name FROM departments WHERE budget >= 50000;
   ```
4. Create `tests/invalid/ex_departments_type.sql` and **work out the line and column yourself** before running:
   ```sql
   -- expect: 3 SEMANTIC
   -- at: ?:?
   SELECT id FROM departments WHERE name > 10;
   ```
5. `make test` — both new tests and all existing tests must pass.
6. Bonus: try the table name `teachers(id, name, salary)` instead. Three existing tests now fail.
   Find out why (hint: `tests/invalid/m1_s02_*.sql`, `m1_s11_*.sql` and `m2_s15_*.sql` use those
   names on purpose).
7. M2 part: with `departments` in the schema, predict the result of each line, then run them:
   ```sql
   INSERT INTO departments VALUES (1, 'CSE');
   INSERT INTO departments (name, budget) VALUES ('EEE', 75000);
   UPDATE departments SET budget = 'high' WHERE id = 1;
   DELETE FROM departments;
   ```

**Be ready to explain:**
* Why is the schema called a *symbol table* here?
* Why is `age = 20.0` valid but `name = 5` invalid?
* Why does `SELECT x FROM nowhere;` report only the table, not the column `x`?
* How does the test runner decide PASS/FAIL? (exit code, category, `-- at:`, `-- contains:`)
* Why can a DECIMAL column store `4` but an INTEGER column cannot store `3.5`?
* Why is `DELETE FROM students;` only a *warning*, while `INSERT INTO students VALUES (1);` is an *error*?

---

## For everyone
* Explain the full path of one query: characters → tokens (Flex) → AST (Bison) → checks (C) → exit code.
* Run `bash scripts/verify.sh m2` and explain each line of its result.
