#!/usr/bin/env bash
# 良好档：受控对照实验（A 基线 vs B 改进）
#
#   A = 基础 schema（3 表）+ 默认参数，跑 A_H 小时
#   B = 丰富 schema（分区/视图/枚举/域/表达式索引/部分索引）
#       + 6 段参数轮换（关 NL / 关 hash / 关 merge / 开并行 / 小 work_mem / 分区优化），跑 B_H 小时
#
# 两者同一编译、同一机器；A 结束清掉 .gcda 再跑 B，
# 所以 cov_A.json 与 cov_B.json 是各自独立的覆盖率，可以直接相减。
#
# 用法: bash 05_run_ab.sh [A小时] [B小时]     默认 1 1
set -euo pipefail

ROOT="${ROOT:-$HOME/pgfuzz}"
A_H="${1:-1}"
B_H="${2:-1}"
PG="$ROOT/pg"
DATA="$ROOT/data"
export PATH="$ROOT/pginst/bin:$PATH"
TGT_A="host=127.0.0.1 port=5432 dbname=test user=postgres"
TGT_B="host=127.0.0.1 port=5432 dbname=testx user=postgres"
PSQL="psql -q -h 127.0.0.1 -U postgres"

stop()  { pg_ctl -D "$DATA" -m fast -w stop >/dev/null 2>&1 || true; }
start() { pg_ctl -D "$DATA" -l "$ROOT/pg.log" -w start >/dev/null; }
reset_gcda() { find "$PG" -name '*.gcda' -delete; }
cov() { gcovr -r "$PG" --branches --json-pretty -o "$1" >/dev/null 2>&1; }
totals() { python3 -c "
import json,sys
d=json.load(open(sys.argv[1],encoding='utf-8-sig'))
print('{}/{}'.format(d.get('branch_covered'),d.get('branch_total')))" "$1"; }

trap stop EXIT

start
$PSQL -d postgres -c "SELECT 1 FROM pg_database WHERE datname='testx'" | grep -q 1 \
  || createdb -h 127.0.0.1 -U postgres testx
echo "==> 建 schema（test=基础，testx=基础+丰富）"
$PSQL -d test  -f "$ROOT/schema_basic.sql"
$PSQL -d testx -f "$ROOT/schema_basic.sql"
$PSQL -d testx -f "$ROOT/schema_extra.sql"

# ---------- 组 A：基线 ----------
echo "==> 组 A（基线） $A_H h"
stop; reset_gcda; start
$PSQL -d postgres -c "ALTER SYSTEM RESET ALL;"  >/dev/null 2>&1 || true
$PSQL -d postgres -c "SELECT pg_reload_conf();" >/dev/null 2>&1 || true
SECS_A=$(python3 -c "print(int(float('$A_H') * 3600))")
L0=$(wc -l < "$ROOT/pg.log")
timeout "$SECS_A" sqlsmith --target="$TGT_A" --max-queries=100000000 \
  > "$ROOT/sqlsmith_A.log" 2>&1 || true
stop
cov "$ROOT/cov_A.json"
A_TRAP=$(tail -n "+$((L0 + 1))" "$ROOT/pg.log" | grep -c 'TRAP:' || true)
echo "    A 完成：分支 $(totals "$ROOT/cov_A.json")，TRAP=$A_TRAP"

# ---------- 组 B：改进 ----------
echo "==> 组 B（改进） $B_H h，6 段参数轮换"
reset_gcda; start
SLICE=$(python3 -c "print(max(60, int(float('$B_H') * 3600 / 6)))")
PHASES=(
  'enable_nestloop=off'
  'enable_hashjoin=off'
  'enable_mergejoin=off'
  'max_parallel_workers_per_gather=4 min_parallel_table_scan_size=0 min_parallel_index_scan_size=0'
  'work_mem=2MB'
  'enable_partitionwise_join=on enable_partitionwise_aggregate=on'
)
L1=$(wc -l < "$ROOT/pg.log")
i=0
for spec in "${PHASES[@]}"; do
  i=$((i + 1))
  $PSQL -d postgres -c "ALTER SYSTEM RESET ALL;" >/dev/null 2>&1 || true
  for kv in $spec; do
    key="${kv%%=*}"; val="${kv#*=}"
    $PSQL -d postgres -c "ALTER SYSTEM SET ${key} = '${val}';" >/dev/null 2>&1 || true
  done
  $PSQL -d postgres -c "SELECT pg_reload_conf();" >/dev/null 2>&1 || true
  echo "    phase $i/6: $spec"
  timeout "$SLICE" sqlsmith --target="$TGT_B" --max-queries=100000000 \
    >> "$ROOT/sqlsmith_B.log" 2>&1 || true
done
stop
cov "$ROOT/cov_B.json"
B_TRAP=$(tail -n "+$((L1 + 1))" "$ROOT/pg.log" | grep -c 'TRAP:' || true)
echo "    B 完成：分支 $(totals "$ROOT/cov_B.json")，TRAP=$B_TRAP"

{
  echo "组 A(基线)  分支 $(totals "$ROOT/cov_A.json")  TRAP=$A_TRAP"
  echo "组 B(改进)  分支 $(totals "$ROOT/cov_B.json")  TRAP=$B_TRAP"
} > "$ROOT/ab_faults.txt"
cat "$ROOT/ab_faults.txt"

echo
echo "下一步: python3 04_tables.py    # 会自动多生成 report/compare.md"
