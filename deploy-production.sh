#!/bin/bash
set -e

SSH_HOST="matthew-production"
REMOTE_API_DIR="/home/james/servers/matthew-api/current"
REMOTE_NEXT_DIR="/home/james/matthew-next"

# Parse flags
DEPLOY_BACKEND=false
DEPLOY_FRONTEND=false

if [[ $# -eq 0 ]]; then
  DEPLOY_BACKEND=true
  DEPLOY_FRONTEND=true
else
  for arg in "$@"; do
    case $arg in
      --backend)  DEPLOY_BACKEND=true ;;
      --frontend) DEPLOY_FRONTEND=true ;;
    esac
  done
fi

# ─── Backend ──────────────────────────────────────────────
if $DEPLOY_BACKEND; then
  # Capistrano 部署的是 matthew-api「本機目前的分支」(config/deploy.rb 的 ask :branch),
  # 而且 capistrano/rails 會自動跑 migration。2026-12-02 曾在 dev 上跑這支,
  # 把 dev 和它的 migration 一起上了 production。所以只准從乾淨、和 origin 同步的 main 部署。
  API_BRANCH=$(git -C matthew-api rev-parse --abbrev-ref HEAD)
  if [[ "$API_BRANCH" != "main" ]]; then
    echo "✋ matthew-api 目前在 '$API_BRANCH',production 只能從 main 部署。先 git checkout main。" >&2
    exit 1
  fi
  git -C matthew-api fetch -q origin main
  if [[ -n "$(git -C matthew-api status --porcelain)" ]] || \
     [[ "$(git -C matthew-api rev-parse HEAD)" != "$(git -C matthew-api rev-parse origin/main)" ]]; then
    echo "✋ matthew-api 的 main 有未提交的改動,或和 origin/main 不同步。Capistrano 部署的是 origin 上的 main。" >&2
    exit 1
  fi

  echo ""
  echo "━━━ [Backend 1/3] Capistrano deploy ━━━"
  (cd matthew-api && cap production deploy)

  echo ""
  echo "━━━ [Backend 2/3] Puma restart ━━━"
  (cd matthew-api && cap production puma:restart)

  echo ""
  echo "━━━ [Backend 3/3] Sidekiq restart ━━━"
  ssh "$SSH_HOST" bash << 'ENDSSH'
set -e
echo "Killing existing sidekiq processes..."
pkill -f "sidekiq" 2>/dev/null || true
sleep 2
echo "Starting sidekiq in screen session 'sidekiq'..."
screen -S sidekiq -X quit 2>/dev/null || true
screen -dmS sidekiq bash -lc 'cd /home/james/servers/matthew-api/current && bundle exec sidekiq -C config/sidekiq.yml -e production'
echo "Sidekiq started. Use 'screen -r sidekiq' to attach."
ENDSSH

  # Capistrano releases are not git checkouts; it writes the deployed SHA to REVISION.
  API_SHA=$(ssh "$SSH_HOST" "cat $REMOTE_API_DIR/REVISION" 2>/dev/null || echo "unknown")
fi

# ─── Frontend ─────────────────────────────────────────────
if $DEPLOY_FRONTEND; then
  echo ""
  echo "━━━ [Frontend 1/1] Build and deploy ━━━"
  ssh -A "$SSH_HOST" bash << 'ENDSSH'
set -e
cd /home/james/matthew-next
git checkout yarn.lock
git pull origin main
source ~/.nvm/nvm.sh
nvm use 20.9.0
yarn install
yarn build
pm2 restart matthew-next
echo "Frontend deployed!"
ENDSSH

  NEXT_SHA=$(ssh "$SSH_HOST" "cd $REMOTE_NEXT_DIR && git rev-parse HEAD" 2>/dev/null || echo "unknown")
fi

{
  echo "## $(date '+%Y-%m-%d %H:%M') — production — $(whoami)"
  if $DEPLOY_BACKEND; then echo "- matthew-api: ${API_SHA}"; fi
  if $DEPLOY_FRONTEND; then echo "- matthew-next: ${NEXT_SHA}"; fi
  echo ""
} >> "$(dirname "$0")/DEPLOYS.md"

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "  Production deployment done!"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
