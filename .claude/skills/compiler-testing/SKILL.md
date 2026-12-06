---
name: compiler-testing
description: Build, debug and test QueryGuard using Flex, Bison and GCC; verify diagnostics, semantic rules, exit codes and robustness.
---
Inspect the toolchain and build instructions. Run a clean build, inspect generator/compiler warnings, and test at least five valid and five invalid queries covering lexical, syntax and semantic failures. Include negative cases for unknown tables/columns, mismatched data types, INSERT arity, trailing input, and recovery or repeat runs as applicable. Assert expected error category and exit status, not just printed output. Test the supported subset and document unsupported cases. Where supported, run sanitizer builds; do not claim unexecuted tests passed. Save reproducible commands and a concise test report. Fix regressions and rerun. Do not change expected outputs just to hide bugs.
