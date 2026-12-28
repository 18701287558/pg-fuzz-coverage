#!/usr/bin/env bash
set -uo pipefail
export PATH=/c/pgwin/pginst-ucrt/bin:/ucrt64/bin:/usr/bin:$PATH
D=/c/pgwin
echo "== stop old server =="
pg_ctl -D $D/data -m fast -w stop >/dev/null 2>&1 || true
echo "== initdb (ucrt build) =="
rm -rf $D/data-ucrt
initdb -D $D/data-ucrt -U postgres --auth=trust --encoding=UTF8 --locale=C > $D/initdb_ucrt.log 2>&1 && echo INITDB_OK || { echo INITDB_FAIL; tail -5 $D/initdb_ucrt.log; exit 1; }
pg_ctl -D $D/data-ucrt -l $D/pg_ucrt.log -w start && echo STARTED
createdb -h 127.0.0.1 -U postgres test && echo DB_OK
psql -q -h 127.0.0.1 -U postgres -d test -f $D/schema_basic.sql >/dev/null 2>&1 && echo SCHEMA_OK
psql -h 127.0.0.1 -U postgres -tAc "select count(*) from t1"
echo "== sqlsmith 15min =="
cd $D/sqlsmith
nohup ./sqlsmith.exe --target="host=127.0.0.1 port=5432 dbname=test user=postgres" --max-queries=1000000 > $D/sqlsmith_run.log 2>&1 &
SPID=$!
echo "sqlsmith pid=$SPID"
# 等 15 分钟或进程结束
for i in $(seq 1 180); do
  sleep 5
  kill -0 $SPID 2>/dev/null || { echo "sqlsmith exited early"; break; }
  if [ $i -eq 180 ]; then kill $SPID 2>/dev/null; echo "timebox hit"; break; fi
done
sleep 2
echo "== stop server to flush gcda =="
pg_ctl -D $D/data-ucrt -m fast -w stop
echo "== sqlsmith log tail =="
tail -5 $D/sqlsmith_run.log
echo "== TRAP count =="
grep -c 'TRAP:' $D/pg_ucrt.log || true
echo RUN_DONE