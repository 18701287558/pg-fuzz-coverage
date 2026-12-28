# A/B 对照实验结果

**表 3 A/B 对照结果**

| 指标 | A 基线 | B 改进 | 变化 |
|---|---|---|---|
| 分支命中/总数 | 62150/280620 | 65108/280348 | +2958 |
| 分支覆盖率 | 22.15% | 23.22% | +1.08 pp |
| 行命中/总数 | 126785/412255 | 133787/411639 | +7002 |
| 行覆盖 | 126785/412255 | 133787/411639 | +7002（+1.75 pp） |
| 函数覆盖 | 9232/22235 = 41.52% | 9703/22217 = 43.67% | +471（+2.15 pp） |

说明：两组运行时长各 8 分钟（480 s），使用同一二进制与同一 lcov 采集口径，组前均清空 `.gcda`。A 为默认 schema（基础三表、单实例）；B 在此基础上增加带约束/索引/视图的表，以及 jsonb、数组、范围、uuid、bytea、inet 等多类型表，并以两个 SQLsmith 实例并行生成。

**表 4 分支命中增量 Top 文件（B − A）**

| # | 文件 | A 命中 | B 命中 | 增量 |
|---|---|---|---|---|
| 1 | `src/backend/utils/adt/network.c` | 301 | 475 | +174 |
| 2 | `src/backend/access/gist/gist.c` | 0 | 145 | +145 |
| 3 | `src/backend/access/gin/ginget.c` | 0 | 138 | +138 |
| 4 | `src/backend/utils/adt/numeric.c` | 769 | 900 | +131 |
| 5 | `src/backend/utils/adt/rangetypes_gist.c` | 0 | 130 | +130 |
| 6 | `src/backend/access/gin/gindatapage.c` | 0 | 127 | +127 |
| 7 | `src/backend/access/gist/gistutil.c` | 0 | 113 | +113 |
| 8 | `src/backend/catalog/dependency.c` | 120 | 230 | +110 |
| 9 | `src/backend/access/gin/ginfast.c` | 0 | 109 | +109 |
| 10 | `src/backend/access/gin/ginentrypage.c` | 0 | 94 | +94 |
| 11 | `src/backend/access/gin/ginbtree.c` | 0 | 88 | +88 |
| 12 | `src/backend/utils/adt/selfuncs.c` | 1029 | 1106 | +77 |

增量最大的组件是 `src/backend/utils/adt/network.c`（+174 条分支），主要来自新增约束触发的约束检查、索引选择与规划器分支。
