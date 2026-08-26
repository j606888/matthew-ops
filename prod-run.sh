#!/usr/bin/env bash
#
# 從 stdin 讀一支 Ruby 腳本,送到 production 的 rails runner 執行。
#
# 給自動化(Claude Code / CI)用的入口 —— 互動式 console 請用 prod-console.sh。
#
# 預設「唯讀」:腳本被包進 ActiveRecord::Base.while_preventing_writes,
# 任何 INSERT / UPDATE / DELETE 都會直接丟 ActiveRecord::ReadOnlyError。
# 要真的寫入,必須明確帶 APPLY=1。
#
#   # 唯讀調查(預設)
#   ./prod-run.sh < script.rb
#   ./prod-run.sh <<'RUBY'
#   puts Company.where(snov_status: :pending).count
#   RUBY
#
#   # 寫入(需人工確認過 dry-run 結果)
#   APPLY=1 ./prod-run.sh < repair.rb
#
# 注意 while_preventing_writes 只擋「資料庫寫入」。它擋不住:
#   - 對外部 API 的呼叫(Snov / OpenAI / SendGrid …)
#   - Sidekiq enqueue(寫的是 Redis 不是 MySQL)
#   - 檔案系統寫入
# 這些請在腳本裡自己避開。
#
set -euo pipefail

APPLY="${APPLY:-}"
SCRIPT="$(cat)"

if [[ -z "${SCRIPT//[[:space:]]/}" ]]; then
  echo "prod-run.sh: stdin 是空的,沒有東西可執行。" >&2
  exit 1
fi

if [[ "$APPLY" == "1" ]]; then
  echo "!! APPLY=1 —— 這次執行會實際寫入 production 資料庫 !!" >&2
  PAYLOAD="$SCRIPT"
else
  # 用 eval + TOPLEVEL_BINDING 執行,讓腳本裡的 def / 常數仍定義在 top-level,
  # 同時整段被 while_preventing_writes 包住。
  PAYLOAD="$(cat <<'PRELUDE'
__CLAUDE_SRC__ = <<'__CLAUDE_INVESTIGATE_EOF__'
PRELUDE
)
$SCRIPT
$(cat <<'POSTLUDE'
__CLAUDE_INVESTIGATE_EOF__

ActiveRecord::Base.while_preventing_writes do
  eval(__CLAUDE_SRC__, TOPLEVEL_BINDING, 'investigation.rb')
end
POSTLUDE
)"
fi

printf '%s\n' "$PAYLOAD" | ssh matthew-production \
  "bash -lc 'cd servers/matthew-api/current && ${APPLY:+APPLY=1 }bundle exec rails runner -e production -'"
