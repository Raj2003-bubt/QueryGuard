# QueryGuard — Git and GitHub Workflow

How every verified checkpoint gets from the working folder to GitHub. The short, mandatory
version of these rules is in `CLAUDE.md`; this file explains them and gives the exact commands.

## 1. Setup facts (verified 2026-12-06)

| Item | Value |
|---|---|
| Local repository root | `C:\Users\hp\Desktop\QueryGuard\QueryGuard_Claude_Setup` (WSL: `/mnt/c/Users/hp/Desktop/QueryGuard/QueryGuard_Claude_Setup`) |
| Remote | `origin` → `https://github.com/Raj2003-bubt/QueryGuard.git` |
| Visibility | **PUBLIC** — anything pushed can be read, copied and cached by anyone |
| Branch | `main` (tracks `origin/main`) |
| Build / test environment | WSL Ubuntu 24.04 (flex, bison, gcc, make) |
| Push environment | Windows PowerShell: Git for Windows + GitHub CLI `gh` (logged in as `Raj2003-bubt`) |
| Commit identity (repo-local) | name `Raj2003-bubt`, email `181756858+Raj2003-bubt@users.noreply.github.com` |

Why two environments: the compiler is built with the GNU toolchain in WSL, but the GitHub login lives
in `gh` on Windows. Both use the **same** `.git` folder, so a commit made in WSL is pushed from Windows.

## 2. Checkpoint procedure (every milestone or verified fix)

**Step 1 — verify (WSL):**
```bash
cd /mnt/c/Users/hp/Desktop/QueryGuard/QueryGuard_Claude_Setup
bash scripts/verify.sh m2          # use the milestone label
```
Continue only if it prints `overall: PASS` (clean build, 0 warnings, 0 Bison conflicts, all tests,
all tests again under ASan/UBSan/LSan). Evidence logs land in `docs/evidence/`.

**Step 2 — review and audit (WSL):**
```bash
git add -A
git status --short                 # only intended files?
git diff --staged                  # read the actual change
bash scripts/audit_repo.sh         # must end with "AUDIT: CLEAN" (or every hit explained)
```

**Step 3 — commit (WSL):**
```bash
git commit                         # message: "M2: ..." or "<area>: ..."; body = what changed + test result
```

**Step 4 — push (Windows PowerShell):**
```powershell
git -C "C:\Users\hp\Desktop\QueryGuard\QueryGuard_Claude_Setup" -c credential.helper= -c "credential.helper=!gh auth git-credential" push origin main
```
The `-c` options let `gh` supply the login for this one command only; no global configuration changes.
(Optionally, `gh auth setup-git` makes this permanent — that changes global git config, so only on request.)

**Step 5 — verify the push (PowerShell):**
```powershell
$repo = "C:\Users\hp\Desktop\QueryGuard\QueryGuard_Claude_Setup"
git -C $repo rev-parse HEAD
git -C $repo ls-remote origin refs/heads/main      # must print the same hash
gh api "repos/Raj2003-bubt/QueryGuard/commits?sha=main" --jq '.[0].sha'
```
Report the full hash. If the two hashes differ, the push did **not** succeed — say so.

## 3. Never

* `git push --force`, `--force-with-lease`, `git rebase` / `commit --amend` / `filter-repo` on pushed commits.
* Commit secrets, tokens, passwords, `.env`, private keys, `.claude/settings.local.json`.
* Commit generated files: `build/`, `build-asan/`, `queryguard`, `queryguard-asan`, `tests/last_run.log` (all in `.gitignore`).
* Push a build or test run that was not observed to pass.
* Change repository visibility/settings, create releases/tags/branches, or touch other repositories without the user's approval.

## 4. Troubleshooting

| Symptom | Meaning / fix |
|---|---|
| `gh auth status` says not logged in | Run `gh auth login --web` in PowerShell and finish in the browser. Never paste a token or password into chat. |
| `! [rejected] main -> main (fetch first)` | Remote has commits you don't have. `git fetch origin`, inspect `git log HEAD..origin/main`, then `git merge origin/main` (or ask). **Do not force-push.** |
| `GH007: Your push would publish a private email address` | GitHub's email-privacy setting blocked the push. Check `git log -1 --format=%ae`; it should be the noreply address. |
| `fatal: detected dubious ownership` | Git for Windows ownership check; ask before adding a `safe.directory` entry (it is global configuration). |
| Push succeeded but `ls-remote` hash differs | Something else pushed in between; fetch and investigate before doing anything else. |

## 5. Decisions recorded

* **2026-12-06:** M0 and M1 were first pushed with the author email configured at the time (the user's
  personal address). Later the same day the user approved a one-time rewrite (Option A): the author/committer
  email of M0 and M1 was changed to the noreply address, which also re-parented the following workflow commit,
  and `main` was pushed with `--force-with-lease`. New hashes: M0 `a5ca616`, M1 `3325496`, workflow `ec3f788`
  (old: `298c386`, `4a89d86`, `fe4c1f3`). File contents, messages, names and dates are unchanged. This was an
  approved exception to the "never force-push" rule. All later commits use the GitHub noreply address.
* **2026-12-06:** the course handout `docs/PROJECT GUIDELINES.pdf` is published in the repository by the user's choice.
* The setup files (`CLAUDE.md`, `MASTER_PROMPT.md`, `START_HERE.txt`, `.claude/skills/`) and the
  `Co-Authored-By: Claude` commit trailers are public, which documents the AI assistance. Confirm the
  instructor's AI-assistance policy before submission.
