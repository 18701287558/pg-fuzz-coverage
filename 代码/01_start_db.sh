#!/usr/bin/env bash
# 初始化并启动插桩版 PostgreSQL，创建 test 库
set -euo pipefail

ROOT="${ROOT:-$HOME/pgfuzz}"
DATA="$ROOT/data"
export PATH="$ROOT/pginst/bin:$PATH"

if [ ! -f "$DATA/PG_VERSION" ]; then
  echo "==> initdb（trust 认证，空密码）"
  initdb -D "$DATA" -U postgres --auth=trust --encoding=UTF8 --locale=C
fi

grep -q '^listen_addresses' "$DATA/postgresql.conf" \
  || echo "listen_addresses = 'localhost'" >> "$DATA/postgresql.conf"

pg_ctl -D "$DATA" -l "$ROOT/pg.log" -w start
psql -h 127.0.0.1 -U postgres -c 'SELECT version();'

psql -h 127.0.0.1 -U postgres -d postgres -tAc \
  "SELECT 1 FROM pg_database WHERE datname='test'" | grep -q 1 \
  || createdb -h 127.0.0.1 -U postgres test

echo "==> 载入基础 schema（3 张表 + 样例数据）"
psql -q -h 127.0.0.1 -U postgres -d test -f "$ROOT/schema_basic.sql"

echo "==> 库已就绪：host=127.0.0.1 port=5432 dbname=test user=postgres"
echo "下一步：bash 02_run_fuzz.sh 0.2 sqlsmith   # 先跑 12 分钟冒烟"
