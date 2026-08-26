#!/bin/bash
# Run this BEFORE merging dev into main and deploying to production.
# It shows pending migrations and creates a database backup.
set -e

SSH_HOST="matthew-production"
REMOTE_API_DIR="/home/james/servers/matthew-api/current"

# 一律走 `ssh host bash -l`:非 login shell 讀不到 ~/.bash_profile 裡的 MYSQL_* ,
# rails runner 會死在 "issue connecting to your database"。腳本從 stdin 餵進去,
# 這樣也不用跟 ssh 的引號脫逃打架(舊寫法 ssh host bash -c "..." 的引號會被吃掉,
# 遠端拿到的是沒有參數的 source)。

echo ""
echo "━━━ [Check 1] Pending migrations on production ━━━"
ssh "$SSH_HOST" bash -l << ENDSSH
cd $REMOTE_API_DIR && bundle exec rails db:migrate:status RAILS_ENV=production 2>&1
ENDSSH

echo ""
echo "━━━ [Check 2] Current schema version on production ━━━"
ssh "$SSH_HOST" bash -l << ENDSSH
cd $REMOTE_API_DIR && RAILS_ENV=production bundle exec rails runner "puts ActiveRecord::Base.connection.select_value('SELECT version FROM schema_migrations ORDER BY version DESC LIMIT 1')" 2>/dev/null
ENDSSH

echo ""
echo "━━━ [Check 3] Disk space available ━━━"
ssh "$SSH_HOST" df -h /home/james

echo ""
echo "━━━ [Check 4] Create DB backup ━━━"
ssh "$SSH_HOST" bash -l << 'ENDSSH'
set -e
cd /home/james/servers/matthew-api/current
BACKUP_FILE="/home/james/backups/matthew_pre_release_$(date +%Y%m%d_%H%M%S).sql.gz"
mkdir -p /home/james/backups
DB_NAME=$(RAILS_ENV=production bundle exec rails runner "puts Rails.configuration.database_configuration['production']['database']" 2>/dev/null)
DB_USER=$(RAILS_ENV=production bundle exec rails runner "puts Rails.configuration.database_configuration['production']['username']" 2>/dev/null)
DB_PASS=$(RAILS_ENV=production bundle exec rails runner "puts Rails.configuration.database_configuration['production']['password']" 2>/dev/null)
DB_HOST=$(RAILS_ENV=production bundle exec rails runner "puts Rails.configuration.database_configuration['production']['host']" 2>/dev/null)
# --single-transaction:沒有它 mysqldump 是逐表讀的,備份中途發生的寫入會讓不同表
# 對不起來。這份備份的用途是「migration 出事時可以回到部署前那一刻」,不一致就沒有意義。
mysqldump --single-transaction --quick --set-gtid-purged=OFF \
  -h "$DB_HOST" -u "$DB_USER" -p"$DB_PASS" "$DB_NAME" | gzip > "$BACKUP_FILE"
echo "✓ Backup saved: $BACKUP_FILE ($(du -h "$BACKUP_FILE" | cut -f1))"
ENDSSH

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "  Pre-release check complete. Review output above, then:"
echo ""
echo "  1. Confirm all 'down' migrations look safe to run"
echo "  2. Pay special attention to these 4 risky migrations:"
echo "     - 20250925064358  rename snov_company_prospects → snov_prospects"
echo "     - 20260213032847  rename bookmark_places → bookmark_items"
echo "     - 20260701021830  drop keyword columns, add keywords (json)"
echo "     - 20260606000001  credit refactor — drops refund columns (CRITICAL)"
echo "  3. Confirm SENTRY_DSN is set in production env"
echo "  4. Merge dev → main in both repos, then run deploy-production.sh"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
