# QueryGuard — standing project instructions

Source of truth: read both pages of `docs/PROJECT GUIDELINES.pdf`. If PDF reading fails, use `docs/GUIDELINE_CHECKLIST.md` and flag the limitation. Follow the master prompt in `MASTER_PROMPT.md` when asked to begin.

- Build a small SQL compiler front end, not a full SQL engine. All actual lexical, syntax and semantic validation must use Flex, Bison and C. No substitute JS/Python parser or hard-coded demo output.
- Prioritize a reproducible CLI with Flex, Bison and real GCC, clear diagnostics, and tested grammar. Only add an optional local GUI after core acceptance checks pass.
- Detect environment and installed tool versions; do not silently treat Apple Clang as GNU GCC. Use configurable tools and request permission for installations. Never change unrelated files, bypass permissions, publish, or push without approval.
- Keep the SQL subset and predefined schema documented. Use bounded memory or proper allocation/cleanup, safe input handling and deterministic exit statuses. Report unsupported syntax honestly. No executing SQL or connecting to real databases.
- Work in small verified stages, preserve working milestones, run builds and tests yourself where possible. Never claim a test passed unless observed; save logs and record remaining blockers.
- Keep source straightforward enough for a three-student viva. Explain changes, provide exercises for all members, and never fabricate contributions. Confirm instructor's AI-assistance rules before submission; do not copy existing implementations.
- Maintain `docs/PROGRESS.md` with verified results, commands, assumptions, known limitations and next steps. Stop scope expansion if the core is not stable.

## Mandatory Git / GitHub workflow (full procedure: `docs/GITHUB_WORKFLOW.md`)

Repository root: this folder. Remote `origin` = https://github.com/Raj2003-bubt/QueryGuard (PUBLIC), branch `main`.
Build/test in WSL Ubuntu; push from Windows PowerShell (`gh` is authenticated there as Raj2003-bubt).

- At every meaningful checkpoint (a milestone or a verified fix): run `bash scripts/verify.sh <label>` and it must print `overall: PASS` (clean build, 0 warnings, 0 conflicts, all tests, sanitizers). Never commit or push a failing build or test run.
- Before committing: review `git diff --staged`, then run `bash scripts/audit_repo.sh`; it must print `AUDIT: CLEAN` or every hit must be explained as a false positive. Never commit secrets, credentials, tokens, `.env` files, personal data, generated files (`build/`, binaries, `tests/last_run.log`) or `.claude/settings.local.json`.
- Commit messages: `M<n>: <summary>` for milestones, `<area>: <summary>` otherwise; body lists what changed and the observed test result; end with the attribution line from the system reminder.
- Push only with `git push origin main` (no `--force`, no `--force-with-lease`, no history rewriting, no deleting remote branches or tags). If the push is rejected, fetch and integrate; never overwrite remote content.
- Verify every push: `git ls-remote origin refs/heads/main` must equal `git rev-parse HEAD`; report the full commit hash. Never claim a push succeeded without this check.
- Ask the user first before: changing repository visibility or settings, creating repositories/branches/tags/releases, rewriting history, changing global git or gh configuration, or pushing anything other than `main`.
- Commit identity for this repo is the GitHub noreply address (repo-local `user.email`). Do not change it, and never put the user's personal email in files.
- Milestone gating: do not start the next milestone until the user approves it.
