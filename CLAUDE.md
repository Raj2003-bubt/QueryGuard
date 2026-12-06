# QueryGuard — standing project instructions

Source of truth: read both pages of `docs/PROJECT GUIDELINES.pdf`. If PDF reading fails, use `docs/GUIDELINE_CHECKLIST.md` and flag the limitation. Follow the master prompt in `MASTER_PROMPT.md` when asked to begin.

- Build a small SQL compiler front end, not a full SQL engine. All actual lexical, syntax and semantic validation must use Flex, Bison and C. No substitute JS/Python parser or hard-coded demo output.
- Prioritize a reproducible CLI with Flex, Bison and real GCC, clear diagnostics, and tested grammar. Only add an optional local GUI after core acceptance checks pass.
- Detect environment and installed tool versions; do not silently treat Apple Clang as GNU GCC. Use configurable tools and request permission for installations. Never change unrelated files, bypass permissions, publish, or push without approval.
- Keep the SQL subset and predefined schema documented. Use bounded memory or proper allocation/cleanup, safe input handling and deterministic exit statuses. Report unsupported syntax honestly. No executing SQL or connecting to real databases.
- Work in small verified stages, preserve working milestones, run builds and tests yourself where possible. Never claim a test passed unless observed; save logs and record remaining blockers.
- Keep source straightforward enough for a three-student viva. Explain changes, provide exercises for all members, and never fabricate contributions. Confirm instructor's AI-assistance rules before submission; do not copy existing implementations.
- Maintain `docs/PROGRESS.md` with verified results, commands, assumptions, known limitations and next steps. Stop scope expansion if the core is not stable.
