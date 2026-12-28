#!/usr/bin/env bash
# 重复实验 v2：先起服务再 drop/create，避免 schema 累积；A'(basic) 与 B(rich) 交替各 2 轮，300 s
set -uo pipefail
export PATH=/c/pgwin/pginst-ucrt/bin:/c/pgwin/msys64/usr/bin:/c/pgwin/msys64/ucrt64/bin:/c/Windows/system32:/c/Windows
D=/c/pgwin
SRC=$D/postgresql-17.12
PSQL="psql -q -h 127.0.0.1 -U postgres"
TGT="host=127.0.0.1 port=5432 dbname=test user=postgres"
SECS=${1:-300}
LOGF=$D/pg_rep.log
LCOV=$D/msys64/usr/bin/lcov
GCOV=$D/msys64/ucrt64/bin/gcov.exe
start() { pg_ctl -D $D/data-ucrt -l $LOGF -w start >/dev/null 2>&1; sleep 1; }
stop()  { pg_ctl -D $D/data-ucrt -m fast -w stop >/dev/null 2>&1; }
zero()  { find $SRC -name '*.gcda' -delete; }
cov()   { "$LCOV" -c -d $SRC -o $1 --gcov-tool "$GCOV" --rc lcov_branch_coverage=1 > $D/lcov_$2.log 2>&1 && echo "  cov ok $(stat -c %s $1)B" || echo "  cov FAIL $2"; }
clean_db() {
  $PSQL -d postgres -c "select pg_terminate_backend(pid) from pg_stat_activity where datname='test' and pid<>pg_backend_pid();" >/dev/null 2>&1
  $PSQL -d postgres -c "drop database if exists test with (force);" >/dev/null 2>&1
  $PSQL -d postgres -c "create database test;" >/dev/null 2>&1
  $PSQL -d postgres -c "ALTER SYSTEM RESET ALL;" >/dev/null 2>&1
  pg_ctl -D $D/data-ucrt reload >/dev/null 2>&1
}
run_group() {
  local name=$1 kind=$2
  echo "=== $name ($kind) start $(date +%H:%M:%S) ==="
  start; clean_db; zero
  $PSQL -d test -f $D/schema_basic.sql >/dev/null 2>&1
  if [ "$kind" = rich ]; then
    $PSQL -d test -f $D/schema_extra.sql >/dev/null 2>&1
    $PSQL -d test -f $D/schema_rich.sql >/dev/null 2>&1
  fi
  local t1=$($PSQL -d test -tAc 'select count(*) from t1' 2>/dev/null)
  local doc=$($PSQL -d test -tAc "select count(*) from to_regclass('doc_items')::text" 2>/dev/null)
  local docn=$($PSQL -d test -tAc "select case when to_regclass('doc_items') is null then 0 else (select count(*) from doc_items) end" 2>/dev/null)
  echo "  schema check: t1=$t1 doc_items=$docn"
  local L0=$(wc -l < $LOGF)
  : > $D/rep_${name}.1.log; : > $D/rep_${name}.2.log
  timeout $SECS $D/sqlsmith/sqlsmith.exe --target="$TGT" --max-queries=1000000 >> $D/rep_${name}.1.log 2>&1 &
  timeout $SECS $D/sqlsmith/sqlsmith.exe --target="$TGT" --max-queries=1000000 >> $D/rep_${name}.2.log 2>&1 &
  wait
  stop
  local T=$(tail -n "+$((L0+1))" $LOGF | grep -c 'TRAP:')
  echo "  TRAP=$T"
  cov $D/cov_rep_${name}.info rep_${name}
  zero
  echo "=== $name DONE $(date +%H:%M:%S) TRAP=$T ==="
}
stop
run_group AP1 basic
run_group B1  rich
run_group AP2 basic
run_group B2  rich
echo "ALL_REP_DONE"