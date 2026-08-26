# matthew-ops

Shared root for the [matthew-api](https://github.com/j606888/matthew-api) and
[matthew-next](https://github.com/j606888/matthew-next) projects. This repo only
tracks what's common to both: `CLAUDE.md`, deploy/prod scripts, and small
cross-repo tooling. `matthew-api/` and `matthew-next/` are cloned as siblings next
to these files but are independent git repos with their own remotes — they are
gitignored here, not part of this repo's history.

## Layout

- `CLAUDE.md` — instructions for Claude Code; also the best overview of how the
  two projects relate.
- `deploy-staging.sh` / `deploy-production.sh` — deploy both projects (or one, via
  `--backend` / `--frontend`). See `CLAUDE.md` for the deploy rhythm.
- `pre-release-check.sh`, `prod-console.sh`, `prod-run.sh` — pre-deploy checks and
  production access; see `CLAUDE.md`.
- `DEPLOYS.md` — auto-appended log of which commit was deployed on each side, per
  deploy run.
- `scripts/mboth.sh` — run one git command against both `matthew-api` and
  `matthew-next` at once (e.g. `mboth status -sb`). Source it from your shell rc.
- `matthew.code-workspace` — open both projects side by side in VS Code with a
  single window.

## Setup on a new machine

```bash
git clone git@github.com:j606888/matthew-ops.git matthew
cd matthew
git clone git@github.com:j606888/matthew-api.git
git clone git@github.com:j606888/matthew-next.git
echo 'source '"$(pwd)"'/scripts/mboth.sh' >> ~/.zshrc
```
