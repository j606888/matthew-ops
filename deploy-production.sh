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

  API_SHA=$(ssh "$SSH_HOST" "cd $REMOTE_API_DIR && git rev-parse HEAD" 2>/dev/null || echo "unknown")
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
