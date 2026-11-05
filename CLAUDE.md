# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

---

## Repository Structure

`~/projects/matthew` is itself a small git repo (`matthew-ops`,
github.com/j606888/matthew-ops) that tracks only this file, the root-level scripts
below, and `.claude/`. It holds two independent projects, each with its own git
remote, its own git history, and its own `CLAUDE.md` — both are gitignored here,
not nested inside this repo:

| Project | Stack | Authority for that project |
|---|---|---|
| `matthew-api/` | Rails 7 JSON API (Ruby 3.1.4, MySQL, Redis, Sidekiq, Devise + JWT) | `matthew-api/CLAUDE.md` — commands, service layer, testing, and the per-feature index into `matthew-api/docs/` |
| `matthew-next/` | Next.js 13 frontend, "EagleTrade AI - MATTHEW NETWORK" (React 18, Tailwind, RTK Query + SWR) | `matthew-next/CLAUDE.md` — architecture, gotchas, design system, plus `matthew-next/docs/` |

**Read the project's own `CLAUDE.md` before working in it** — this file deliberately
does not repeat what those two cover, and they are more detailed and better
maintained. Detailed per-feature docs live in `matthew-api/docs/`; read the relevant
one before touching a feature.

**Domain language and decisions live in `matthew-api/`, for both projects.**
`matthew-api/GLOSSARY.md` holds the canonical terms (e.g. 公司總表, 聯絡人總表, 清單)
and `matthew-api/docs/adr/` holds the hard-to-reverse architecture decisions. Read
both before designing or changing a feature, even when working only in
`matthew-next/` or from this root folder; use the glossary's terms and avoid the
ones it lists under _Avoid_. (Files are created on first use — absent means none yet.)

Commit in each repo separately — `matthew-api`, `matthew-next`, and this root
`matthew-ops` repo each have their own history and remote. There is no single
commit that spans projects; a change to scripts/docs here is a separate commit
from whatever it orchestrates in the other two.

---

## The contract between the two projects

The API speaks **snake_case**; the frontend speaks **camelCase**. Both of the
frontend's API clients (the axios instance and the RTK Query base) convert
automatically in both directions, so never hand-convert keys on either side — write
snake_case in Rails serializers and camelCase in JS. The `multipart/form-data`
exception is documented in `matthew-next/CLAUDE.md`.

**Never show the vendor name "Snov" to customers in the UI.** Any text a
customer can see in the user-facing app (locales, JSX text, toasts, placeholders,
error/hint copy) must not mention Snov — say "資料庫" / "系統" / "API" instead. API
responses, URLs, field names, and enum values like `snov_prospect` are tolerated;
do not rename the API contract to hide it (that was tried and reverted). Admin
pages and code comments are not customer-facing and may keep the name.

Auth is JWT Bearer. The frontend keeps `accessToken` / `refreshToken` in
localStorage and auto-refreshes; the API decodes the token in
`User::ApplicationController` / `Admin::ApplicationController`.

---

## Root-level scripts

| Script | Purpose |
|---|---|
| `pre-release-check.sh` | **Run before merging dev → main and deploying production.** Lists pending production migrations and takes a DB backup. |
| `deploy-staging.sh` | Deploy to staging. No args = backend + frontend; `--backend` / `--frontend` to pick one. |
| `deploy-production.sh` | Same flags, against production. Backend runs Capistrano deploy → Puma restart → Sidekiq restart. |
| `prod-console.sh` | Opens a production Rails console (`ssh matthew-production` → `rails c -e production`). |
| `prod-run.sh` | Runs a Ruby script from stdin on production. **Read-only by default** — the script is wrapped in `while_preventing_writes`; `APPLY=1` is required to write. This is the entry point for automation; `prod-console.sh` is for humans. |

**Deploy rhythm**: staging first, confirm it looks right, then production. Do not
deploy production on your own initiative — that call is the user's.

**Cross-repo helpers**: `scripts/mboth.sh` (sourced from `~/.zshrc`) runs any git
command against both `matthew-api` and `matthew-next` at once, e.g.
`mboth status -sb` or `mboth branch`. `matthew.code-workspace` opens both projects
side by side in VS Code so their git state is visible together. Both deploy
scripts append the commit actually deployed on each side to `DEPLOYS.md` after a
successful run, so you can look up what was live together on a given date.

Production is read-safe to inspect (`./prod-run.sh < script.rb`, or `prod-console.sh`
for an interactive session), but any script that writes must be dry-run first and
confirmed with the user. For customer-reported bugs, use the `/investigate` command. See `matthew-api/docs/investigations/` for past
incident write-ups and their diagnostic scripts.
