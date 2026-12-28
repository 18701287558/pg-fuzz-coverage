# 本机真跑结果（PostgreSQL 17.12 + SQLsmith）

> 全部数据由 2026-12-14 在本机真实运行得到，原始凭证见同目录
> `evidence.txt`、`evidence_screenshot.png`、`coverage.info`、`coverage_summary.json`。

## 运行条件

| 项目 | 内容 |
|---|---|
| 数据库 | PostgreSQL 17.12（x86_64-w64-mingw32，MSYS2 UCRT64 编译） |
| 编译选项 | `--enable-cassert --enable-debug --enable-coverage`（断言 + gcov 插桩） |
| 平台 | Windows + MSYS2（无 WSL/无 Docker） |
| 工具 | SQLsmith 146e8a5（`--target="host=127.0.0.1 port=5432 dbname=test user=postgres"`） |
| 数据库 schema | `t1/t2/t3` 三张用户表（共 1200 行），另有系统表参与生成 |
| 运行时长 | 两轮合计约 26 分钟：11:03:05–11:18:15（仅系统表）、11:25:56–11:36:47（含用户表） |
| 断言失败数 | 0（`grep -c 'TRAP:' pg_ucrt.log pg_ucrt2.log` → 0 / 0） |

## 表 1：覆盖率汇总（lcov 采集，`--rc lcov_branch_coverage=1`）

| 指标 | 命中 | 总数 | 覆盖率 |
|---|---|---|---|
| 分支（branch） | 70054 | 283096 | **24.75%** |
| 行（line） | 142512 | 416094 | 34.25% |
| 函数（function） | 10223 | 22409 | 45.62% |

## 表 2：分支覆盖 Top 文件（按分支总数，完整表见 `coverage_summary.md`）

| # | 文件 | 分支% | 分支(命中/总数) | 行% |
|---|---|---|---|---|
| 1 | `src/backend/commands/tablecmds.c` | 6.7% | 360/5406 | 11.0% |
| 2 | `src/backend/utils/adt/ruleutils.c` | 26.2% | 1015/3869 | 36.4% |
| 3 | `src/backend/nodes/equalfuncs.funcs.c` | 10.4% | 333/3208 | 18.3% |
| 4 | `src/backend/access/heap/heapam.c` | 37.9% | 1158/3057 | 58.7% |
| 5 | `src/backend/utils/adt/formatting.c` | 12.2% | 318/2616 | 20.6% |
| 6 | `src/backend/utils/adt/numeric.c` | 33.5% | 858/2564 | 50.5% |

## A/B 对照（对应报告表 4）

| 指标 | A 基线（基础 schema、单实例） | A′ 对照（基础 schema、双实例） | B 改进（富 schema + 多类型表、双实例） |
|---|---|---|---|
| 分支 | 62150 / 280620 = 22.15% | 63979 / 280348 = 22.82% | 65108 / 280348 = **23.22%** |
| 行 | 126785 / 412255 = 30.75% | 131232 / 411639 = 31.88% | 133787 / 411639 = **32.50%** |
| 函数 | 9232 / 22235 = 41.52% | 9570 / 22217 = 43.08% | 9703 / 22217 = **43.67%** |

定向增量（B−A）：`access/gin/ginget.c` 0→138、`access/gin/gindatapage.c` 0→127、`access/gist/gist.c` 0→145、`utils/adt/rangetypes_gist.c` 0→130、`utils/adt/network.c` +174、`utils/adt/numeric.c` +131。完整对比见 `compare.md` / `compare.png`。
增益拆分：并发生成强度贡献 +0.67 pp（A→A′），富 schema 与多类型表再贡献 +0.40 pp（A′→B）。A/A′/B 三组运行的 `TRAP:` 计数均为 0。

## 怎么解读（写进报告讨论部分）

- 分支覆盖率 24.75% 是**26 分钟单轮 SQLsmith** 的基线结果：SQLsmith 主要覆盖"查询生成 → parse/analyze → planner → executor"这条链路，
  对 DDL/工具命令类分支（如 `tablecmds.c` 只有 6.7%）几乎不触达，因此总分支覆盖率明显低于投入更长时间的论文数值。
- 这个基线数字的用处：**良好档**要求"在此基础上改进并提升覆盖率"——本轮已用同口径完成 A/B 对照（表 3），
  改进方案定向提升了子系统覆盖但整体只 +0.16 pp，未达到"整体提升"的预期，原因与后续方向见报告 4.3.4。
- "0 条断言失败"本身也是可写的结果：cassert 构建下 26 分钟未触发断言，说明该强度下未发现 PG 自身缺陷；
  报告中应如实写"未发现"，并说明为什么（时长、覆盖率、生成器侧重），而不是伪造故障。

## 复现

```bash
# Windows/MSYS2 本机路径（本次环境）
bash 00_setup.sh        # 仅 Linux 用；本机是手工编译 PG + libpqxx，见 evidence.txt 顶部记录
bash 01_start_db.sh     # 起库（本机实际用 initdb data-ucrt + postgres -D）
bash 02_run_fuzz.sh 1   # 跑 1 小时 SQLsmith
bash 03_collect.sh      # 停库 + lcov/gcovr 采集
```
