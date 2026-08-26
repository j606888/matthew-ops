#!/usr/bin/env bash
#
# 快速進入 production 的 Rails console
#
#   1. ssh matthew-production
#   2. cd servers/matthew-api/current
#   3. bundle exec rails c -e production
#
set -euo pipefail

ssh -t matthew-production \
  'bash -lc "cd servers/matthew-api/current && bundle exec rails c -e production"'
