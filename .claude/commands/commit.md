# Commit changes in this monorepo

This project is a monorepo with two separate git repositories:
- `matthew-api/` — Rails 7 backend
- `matthew-next/` — Next.js 13 frontend

## Workflow

When asked to commit, always follow these steps in order:

### 1. Survey both repos
Run these in parallel to understand what changed:
```bash
cd /Users/dingding/projects/matthew/matthew-api && git status && git diff --stat && git log --oneline -3
cd /Users/dingding/projects/matthew/matthew-next && git status && git diff --stat && git log --oneline -3
```

### 2. Commit matthew-api (if it has changes)
```bash
cd /Users/dingding/projects/matthew/matthew-api
# stage relevant files, then commit
git commit -m "..."
```
- Group logically related changes into separate commits when the diff spans distinct features
- Always use a HEREDOC for the commit message to avoid shell escaping issues

### 3. Commit matthew-next (if it has changes)
```bash
cd /Users/dingding/projects/matthew/matthew-next
# stage relevant files, then commit
git commit -m "..."
```
- Same rules as above

### 4. Return to the monorepo root
```bash
cd /Users/dingding/projects/matthew
```

## Commit message style

Follow the existing log style in each repo (check `git log --oneline -5`). Generally:
- Subject line: imperative, ≤72 chars, describes *what and why* not *how*
- Body: bullet points for key decisions if the change is non-trivial
- Always append: `Co-Authored-By: Claude Sonnet 4.6 <noreply@anthropic.com>`

## Important rules

- **Never use `git add -A` or `git add .`** — always stage files by name to avoid committing unintended files (.env, logs, tmp/)
- Do not push unless explicitly asked
- If a pre-commit hook fails, fix the issue and create a **new** commit (never `--amend` without explicit instruction)
- After all commits are done, confirm with the user by listing what was committed in each repo
