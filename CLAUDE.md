# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

---

## Repository Structure

`~/projects/matthew` is a plain directory, **not** a git repository. It holds two
independent projects, each with its own git remote and its own `CLAUDE.md`:

| Project | Stack | Authority for that project |
|---|---|---|
| `matthew-api/` | Rails 7 JSON API (Ruby 3.1.4, MySQL, Redis, Sidekiq, Devise + JWT) | `matthew-api/CLAUDE.md` — commands, service layer, testing, and the per-feature index into `matthew-api/docs/` |
| `matthew-next/` | Next.js 13 frontend, "EagleTrade AI - MATTHEW NETWORK" (React 18, Tailwind, RTK Query + SWR) | `matthew-next/CLAUDE.md` — architecture, gotchas, design system, plus `matthew-next/docs/` |

**Read the project's own `CLAUDE.md` before working in it** — this file deliberately
does not repeat what those two cover, and they are more detailed and better
maintained. Detailed per-feature docs live in `matthew-api/docs/`; read the relevant
one before touching a feature.

Commit in each repo separately. There is no root-level commit, and this file itself
is not version controlled.

---

## The contract between the two projects

The API speaks **snake_case**; the frontend speaks **camelCase**. Both of the
frontend's API clients (the axios instance and the RTK Query base) convert
automatically in both directions, so never hand-convert keys on either side — write
snake_case in Rails serializers and camelCase in JS. The `multipart/form-data`
exception is documented in `matthew-next/CLAUDE.md`.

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

Production is read-safe to inspect (`./prod-run.sh < script.rb`, or `prod-console.sh`
for an interactive session), but any script that writes must be dry-run first and
confirmed with the user. For customer-reported bugs, use the `/investigate` command. See `matthew-api/docs/investigations/` for past
incident write-ups and their diagnostic scripts.
