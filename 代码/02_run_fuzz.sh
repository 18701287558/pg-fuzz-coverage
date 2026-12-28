#!/usr/bin/env bash
# 后台模糊测试
# 用法: bash 02_run_fuzz.sh [小时数] [sqlsmith|sqlancer]
set -euo pipefail

ROOT="${ROOT:-$HOME/pgfuzz}"
HOURS="${1:-3}"
TOOL="${2:-sqlsmith}"
SECS=$(python3 -c "print(int(float('$HOURS')*3600))")
[ "$SECS" -gt 0 ] || SECS=600

TARGET="host=127.0.0.1 port=5432 dbname=test user=postgres"

if [ "$TOOL" = "sqlancer" ]; then
  JAR=$(ls "$ROOT"/sqlancer/target/sqlancer*.jar 2>/dev/null | head -1 || true)
  if [ -z "${JAR:-}" ]; then
    echo "没找到 SQLancer jar，先执行："
    echo "  git clone https://github.com/sqlancer/sqlancer $ROOT/sqlancer"
    echo "  cd $ROOT/sqlancer && mvn package -DskipTests"
    exit 1
  fi
  OUT="$ROOT/sqlancer.log"
  nohup timeout "$SECS" java -jar "$JAR" --num-threads 4 --timeout-seconds "$SECS" \
    postgres --oracle NoREC > "$OUT" 2>&1 &
else
  OUT="$ROOT/sqlsmith.log"
  nohup timeout "$SECS" sqlsmith --target="$TARGET" --max-queries=100000000 \
    > "$OUT" 2>&1 &
fi

echo "started pid=$! tool=$TOOL duration=${SECS}s"
echo "log: $OUT"
echo "看进度: tail -f $OUT"
echo "跑完执行: bash 03_collect.sh"
