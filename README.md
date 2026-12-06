# QueryGuard — A Mini SQL Compiler with Syntax Validation and Semantic Error Detection

Compiler Design Lab project: a compiler **front end** for a small SQL subset, built with
**Flex** (lexical analysis), **Bison** (syntax analysis) and **C** (semantic analysis).
It validates SQL; it does not execute it or connect to any database.

> Status: **Milestone M0** — build system, complete lexer, skeleton SELECT grammar, CLI and tests.
> See `docs/PROGRESS.md` for verified results and `docs/STAGE0_PLAN.md` for the full design.

## Build and run (Linux or WSL Ubuntu)

```bash
sudo apt-get install -y build-essential flex bison   # once
make                    # flex + bison + gcc  ->  ./queryguard
make test               # regression tests
make asan               # tests again under AddressSanitizer + UBSan
make clean
```
From Windows PowerShell, run the same commands through WSL, e.g.
`wsl -d Ubuntu --cd /mnt/c/Users/hp/Desktop/QueryGuard/QueryGuard_Claude_Setup -- make test`.

```bash
./queryguard tests/valid/m0_01_select_star.sql
echo "SELECT name, cgpa FROM students;" | ./queryguard
echo "SELECT name FROM students;" | ./queryguard --tokens
```

## Exit status
| Code | Meaning |
|---|---|
| 0 | all statements valid |
| 1 | lexical error |
| 2 | syntax error |
| 3 | semantic error |
| 4 | usage / input error (bad option, missing file, empty input) |

## Project layout
```
src/lexer.l      Flex scanner: tokens, locations, lexical errors
src/parser.y     Bison grammar (LALR(1)), error recovery
src/diag.[ch]    diagnostics and exit codes
src/frontend.h   interface between main.c and the generated scanner/parser
src/main.c       command-line driver
tests/           valid/ and invalid/ .sql cases + run_tests.sh
docs/            plan, progress log, evidence logs
```
