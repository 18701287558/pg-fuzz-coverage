#!/bin/bash
export PATH=/c/pgwin/pginst-ucrt/bin:/c/pgwin/msys64/usr/bin:/c/pgwin/msys64/ucrt64/bin:/c/Windows/system32:/c/Windows
cd /c/pgwin || exit 1
export PGPASSWORD=
s=$(date +%s%N)
timeout 30 ./sqlsmith/sqlsmith.exe --verbose --target="host=127.0.0.1 port=5432 dbname=probe_basic user=postgres" --max-queries=300 > /c/pgwin/sm_v.log 2>&1
rc=$?
e=$(date +%s%N)
echo "rc=$rc ms=$(( (e-s)/1000000 ))" >> /c/pgwin/sm_v.log
echo done
