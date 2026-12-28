#!/usr/bin/env bash
# 停库 → 故障统计 → 覆盖率（txt / html / json）
set -euo pipefail

ROOT="${ROOT:-$HOME/pgfuzz}"
export PATH="$ROOT/pginst/bin:$PATH"
mkdir -p "$ROOT/cov"

echo "==> 停库（覆盖率数据此时才落盘）"
pg_ctl -D "$ROOT/data" -m fast -w stop || true

echo "==> 统计故障"
{
  echo "=== 故障 ==="
  echo "TRAP(断言失败) 次数: $(grep -c 'TRAP:' "$ROOT/pg.log" 2>/dev/null || echo 0)"
  echo "PANIC/崩溃关键行（最多 50 条）:"
  grep -nE 'TRAP:|PANIC:|segmentation fault|terminated by signal' "$ROOT/pg.log" 2>/dev/null | head -50 || true
} | tee "$ROOT/faults.txt"

echo "==> 覆盖率"
cd "$ROOT/pg"
gcovr -r . --branches --txt | tail -12 | tee -a "$ROOT/cov_summary.txt"
gcovr -r . --branches --html-details "$ROOT/cov/index.html" >/dev/null
gcovr -r . --branches --json-pretty -o "$ROOT/cov.json" >/dev/null

echo
echo "html : $ROOT/cov/index.html"
echo "json : $ROOT/cov.json"
echo "下一步: python3 04_tables.py"
