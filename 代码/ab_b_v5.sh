#!/usr/bin/env bash
# B v4：富 schema + 多类型表（jsonb/数组/范围/uuid/bytea/inet）+ 2 实例并行，480 s
set -uo pipefail

export PATH=/c/pgwin/pginst-ucrt/bin:/c/pgwin/msys64/usr/bin:/c/pgwin/msys64/ucrt64/bin:/c/Windows/system32:/c/Windows
SRC=/c/pgwin/postgresql-17.12
D=/c/pgwin
PSQL="psql -q -h 127.0.0.1 -U postgres"
TGT="host=127.0.0.1 port=5432 dbname=test user=postgres"
SECS=${1:-480}
LOGF=$D/pg_b4.log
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

stop
$PSQL -d postgres -c "drop database if exists test;" >/dev/null 2>&1
$PSQL -d postgres -c "create database test;" >/dev/null 2>&1
$PSQL -d postgres -c "ALTER SYSTEM RESET ALL;" >/dev/null 2>&1
zero
start
$PSQL -d test -f $D/schema_basic.sql >/dev/null 2>&1 && echo "  schema_basic ok"
$PSQL -d test -f $D/schema_extra.sql >/dev/null 2>&1 && echo "  schema_extra ok"
$PSQL -d test -f $D/schema_rich.sql >/dev/null 2>&1 && echo "  schema_rich ok"
R1=$($PSQL -d test -tAc "select count(*) from t1" 2>/dev/null)
R2=$($PSQL -d test -tAc "select count(*) from doc_items" 2>/dev/null)
R3=$($PSQL -d test -tAc "select count(*) from range_demo" 2>/dev/null)
echo "  rows t1=$R1 doc=$R2 range=$R3"

L0=$(wc -l < $LOGF)
BL=$D/sqlsmith_B4
: > $BL.1.log; : > $BL.2.log
timeout $SECS $D/sqlsmith/sqlsmith.exe --target="$TGT" --max-queries=1000000 >> $BL.1.log 2>&1 &
P1=$!
timeout $SECS $D/sqlsmith/sqlsmith.exe --target="$TGT" --max-queries=1000000 >> $BL.2.log 2>&1 &
P2=$!
wait $P1 $P2
echo "  fuzz done"
stop
B_TRAP=$(tail -n "+$((L0+1))" $LOGF | grep -c 'TRAP:'); echo "  B4 TRAP=$B_TRAP"
cov $D/cov_B4.info B4
zero
echo "B4_DONE TRAP=$B_TRAP"
