#!/usr/bin/env bash
# 良好档本地对照实验（必须用 MSYS2 bash 执行：C:\pgwin\msys64\usr\bin\bash.exe）
#   A = schema_basic，默认参数；B = + schema_extra，6 段参数轮换
#   ！！顺序：停库 → 数 TRAP → lcov 采集 → 再删 .gcda
set -uo pipefail

export PATH=/c/pgwin/pginst-ucrt/bin:/c/pgwin/msys64/usr/bin:/c/pgwin/msys64/ucrt64/bin:/c/Windows/system32:/c/Windows
SRC=/c/pgwin/postgresql-17.12
D=/c/pgwin
PSQL="psql -q -h 127.0.0.1 -U postgres"
TGT="host=127.0.0.1 port=5432 dbname=test user=postgres"
A_SECS=${1:-480}
B_SLICE=${2:-80}
LOGF=$D/pg_ab.log
LCOV=/c/pgwin/msys64/usr/bin/lcov
GCOV=/c/pgwin/msys64/ucrt64/bin/gcov.exe

start() { pg_ctl -D $D/data-ucrt -l $LOGF -w start >/dev/null 2>&1 || true; }
stop()  { pg_ctl -D $D/data-ucrt -m fast -w stop >/dev/null 2>&1 || true; }
zero()  { find $SRC -name '*.gcda' -delete; echo "  gcda zeroed"; }
cov()   {
  "$LCOV" -c -d $SRC -o $1 --gcov-tool "$GCOV" --rc lcov_branch_coverage=1 \
    > $D/lcov_$2.log 2>&1 && echo "  cov ok: $1 ($(stat -c %s $1) bytes)" \
    || { echo "  cov FAIL: $2"; tail -5 $D/lcov_$2.log; }
}

clean_schema() {
  for obj in "view v_order" "table o_item" "table orders" "table dim_region" \
             "table t3" "table t2" "table t1" "type order_state" "domain positive_price"; do
    $PSQL -d test -c "drop $obj cascade;" >/dev/null 2>&1
  done
}
reset_params() {
  $PSQL -d postgres -c "ALTER SYSTEM RESET ALL;" >/dev/null 2>&1 || true
  $PSQL -d postgres -c "SELECT pg_reload_conf();" >/dev/null 2>&1 || true
}

echo "=== A: baseline ($A_SECS s) ==="
stop; clean_schema; start; reset_params
$PSQL -d test -f $D/schema_basic.sql >/dev/null 2>&1 && echo "  schema_basic ok"
ALOG=$D/sqlsmith_A.log; : > $ALOG
L0=$(wc -l < $LOGF)
timeout $A_SECS $D/sqlsmith/sqlsmith.exe --target="$TGT" --max-queries=1000000 >> $ALOG 2>&1
stop
echo "  A fuzz done: $(wc -l < $ALOG) log lines"
A_TRAP=$(tail -n "+$((L0+1))" $LOGF | grep -c 'TRAP:'); echo "  A TRAP=$A_TRAP"
cov $D/cov_A.info A
zero

echo "=== B: improved (6 x $B_SLICE s) ==="
start
$PSQL -d test -f $D/schema_basic.sql >/dev/null 2>&1
$PSQL -d test -f $D/schema_extra.sql >/dev/null 2>&1 && echo "  schema_extra ok"
BLOG=$D/sqlsmith_B.log; : > $BLOG
L1=$(wc -l < $LOGF)
PHASES=(
  'enable_nestloop=off'
  'enable_hashjoin=off'
  'enable_mergejoin=off'
  'max_parallel_workers_per_gather=4'
  'work_mem=2MB'
  'enable_partitionwise_join=on enable_partitionwise_aggregate=on'
)
i=0
for spec in "${PHASES[@]}"; do
  i=$((i+1)); reset_params
  for kv in $spec; do
    key="${kv%%=*}"; val="${kv#*=}"
    $PSQL -d postgres -c "ALTER SYSTEM SET ${key} = '${val}';" >/dev/null 2>&1
  done
  $PSQL -d postgres -c "SELECT pg_reload_conf();" >/dev/null 2>&1
  echo "  phase $i/6: $spec"
  timeout $B_SLICE $D/sqlsmith/sqlsmith.exe --target="$TGT" --max-queries=1000000 >> $BLOG 2>&1
done
reset_params
stop
echo "  B fuzz done: $(wc -l < $BLOG) log lines"
B_TRAP=$(tail -n "+$((L1+1))" $LOGF | grep -c 'TRAP:'); echo "  B TRAP=$B_TRAP"
cov $D/cov_B.info B
zero

echo "=== summary ==="
echo "A_TRAP=$A_TRAP B_TRAP=$B_TRAP"
echo "A_info=$(stat -c %s $D/cov_A.info) B_info=$(stat -c %s $D/cov_B.info)"
echo "AB_DONE"
