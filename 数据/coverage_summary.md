# 覆盖率汇总（SQLsmith 模糊测试，PostgreSQL 17）

| 指标 | 命中 | 总数 | 覆盖率 |
|---|---|---|---|
| 分支 (branch) | 70054 | 283096 | **24.7%** |
| 行 (line) | 142512 | 416094 | 34.2% |
| 函数 (function) | 10223 | 22409 | 45.6% |

## 分支覆盖 Top 文件（按分支总数）

| # | 文件 | 分支% | 分支(命中/总数) | 行% |
|---|---|---|---|---|
| 1 | `./src/backend/commands/tablecmds.c` | 6.7% | 360/5406 | 11.0% |
| 2 | `./src/backend/utils/adt/ruleutils.c` | 26.2% | 1015/3869 | 36.4% |
| 3 | `./src/backend/nodes/equalfuncs.funcs.c` | 10.4% | 333/3208 | 18.3% |
| 4 | `./src/backend/access/heap/heapam.c` | 37.9% | 1158/3057 | 58.7% |
| 5 | `./src/backend/utils/adt/formatting.c` | 12.2% | 318/2616 | 20.6% |
| 6 | `./src/backend/utils/adt/numeric.c` | 33.5% | 858/2564 | 50.5% |
| 7 | `./src/backend/utils/adt/varlena.c` | 27.0% | 670/2479 | 50.4% |
| 8 | `./src/backend/parser/gram.c` | 24.6% | 596/2421 | 25.1% |
| 9 | `./src/backend/utils/adt/timestamp.c` | 16.2% | 369/2281 | 36.1% |
| 10 | `./src/backend/utils/adt/arrayfuncs.c` | 19.7% | 445/2256 | 34.2% |
| 11 | `./src/backend/optimizer/plan/planner.c` | 47.7% | 1021/2140 | 60.0% |
| 12 | `./src/pl/plpgsql/src/pl_exec.c` | 0.5% | 10/2107 | 0.5% |
| 13 | `./src/backend/utils/adt/selfuncs.c` | 53.3% | 1023/1919 | 63.3% |
| 14 | `./src/backend/utils/misc/guc.c` | 36.3% | 694/1911 | 52.7% |
| 15 | `./src/backend/access/transam/xlog.c` | 36.2% | 657/1816 | 57.9% |
