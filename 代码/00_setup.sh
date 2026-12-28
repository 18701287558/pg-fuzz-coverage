#!/usr/bin/env bash
# 一次性环境脚本（Ubuntu 22.04 / 24.04，普通用户执行，不要 sudo bash 整个脚本）
# 产物：$ROOT/pginst（插桩版 PostgreSQL）、sqlsmith、$ROOT/sqlancer（可选）
set -euo pipefail

ROOT="${ROOT:-$HOME/pgfuzz}"
PG_BRANCH="${PG_BRANCH:-REL_17_STABLE}"
mkdir -p "$ROOT"

echo "==> [1/4] apt 依赖"
sudo apt-get update -qq
sudo apt-get install -y -qq build-essential git bison flex libreadline-dev \
  zlib1g-dev libssl-dev pkg-config libicu-dev libxml2-dev libxslt1-dev \
  gcovr python3 autoconf automake libpq-dev libsqlite3-dev

echo "==> [2/4] 拉取 PostgreSQL 源码（$PG_BRANCH）"
if [ ! -d "$ROOT/pg/.git" ]; then
  git clone --depth 1 -b "$PG_BRANCH" https://github.com/postgres/postgres.git "$ROOT/pg"
fi
cd "$ROOT/pg"

echo "==> [3/4] 配置 + 编译插桩版 PG（-O0 --coverage + cassert，约 10~20 分钟）"
if [ ! -f config.status ]; then
  ./configure --enable-cassert --enable-debug --enable-coverage \
    --prefix="$ROOT/pginst" > "$ROOT/configure.log" 2>&1
fi
make -j"$(nproc)" > "$ROOT/make.log" 2>&1
make install > "$ROOT/install.log" 2>&1
echo "PG commit: $(git rev-parse --short HEAD)  ($(git log -1 --format=%cd))"

echo "==> [4/4] 装 SQLsmith"
if ! command -v sqlsmith >/dev/null 2>&1; then
  if ! sudo apt-get install -y -qq sqlsmith 2>/dev/null; then
    echo "    apt 没有 sqlsmith 包，改为源码编译"
    git clone --depth 1 https://github.com/anse1/sqlsmith.git "$ROOT/sqlsmith-src"
    cd "$ROOT/sqlsmith-src"
    autoreconf -i
    ./configure
    make -j"$(nproc)"
    sudo make install
  fi
fi
sqlsmith --help > "$ROOT/sqlsmith_help.txt" 2>&1 || true

echo
echo "环境就绪。下一步：bash 01_start_db.sh"
