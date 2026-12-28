#!/usr/bin/env bash
set -uo pipefail
export PATH=/ucrt64/bin:/usr/bin:/mingw64/bin:$PATH
INST=/c/pgwin/pginst-ucrt
LOG=/c/pgwin
cd /c/pgwin/postgresql-17.12
make distclean >/dev/null 2>&1 || true
echo "=== configure (ucrt) ==="
./configure --host=x86_64-w64-mingw32 --enable-cassert --enable-debug --enable-coverage \
  --disable-nls --without-readline --without-icu --prefix=$INST > "$LOG/configure_ucrt.log" 2>&1 \
  && echo CONFIGURE_OK || { echo CONFIGURE_FAIL; tail -25 "$LOG/configure_ucrt.log"; exit 1; }
echo "=== make (ucrt) ==="
make -j16 -s > "$LOG/make_ucrt.log" 2>&1 && echo MAKE_OK || { echo MAKE_FAIL; tail -30 "$LOG/make_ucrt.log"; exit 1; }
make install -s > "$LOG/install_ucrt.log" 2>&1 && echo INSTALL_OK || { echo INSTALL_FAIL; tail -20 "$LOG/install_ucrt.log"; exit 1; }
echo "=== sqlsmith (master, pqxx8) ==="
cd /c/pgwin/sqlsmith
git fetch -q --depth 1 origin master && git checkout -q FETCH_HEAD && echo "at $(git log -1 --format='%h %ad' --date=short)"
rm -f configure
export PATH="$INST/bin:/ucrt64/bin:$PATH"
export PKG_CONFIG_PATH="$INST/lib/pkgconfig:/ucrt64/lib/pkgconfig"
autoreconf -i > "$LOG/sq6_autoreconf.log" 2>&1 && echo AUTORECONF_OK
./configure --with-postgresql="$INST/bin/pg_config" > "$LOG/sq6_configure.log" 2>&1 && echo SQ_CONFIGURE_OK \
  || { echo SQ_CONFIGURE_FAIL; tail -20 "$LOG/sq6_configure.log"; exit 1; }
make -j16 > "$LOG/sq6_make.log" 2>&1 && echo SQ_MAKE_OK || { echo SQ_MAKE_FAIL; tail -30 "$LOG/sq6_make.log"; exit 1; }
ls -la sqlsmith.exe 2>/dev/null || echo NO_BINARY