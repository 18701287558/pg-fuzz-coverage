# 分布式数据库课程大作业

**基于 SQLsmith 的 PostgreSQL 模糊测试与覆盖率度量**

报告见 [报告.pdf](报告.pdf)（13 页）；同内容的 Markdown 源在 [报告.md](报告.md)。

## 仓库内容

| 目录 / 文件 | 是什么 |
|---|---|
| [报告.pdf](报告.pdf)、[报告.md](报告.md) | 课程报告 |
| [源码/](源码/) | 改过的 SQLsmith 源码（只改了 `postgres.cc` 和 `log.cc`） |
| [代码/](代码/) | 实验脚本、三套 schema、SQLsmith 补丁 |
| [数据/](数据/) | 覆盖率汇总、A/B 对比、重复实验、图表和日志 |

## 实验和结果

在 MSYS2 下编译 PostgreSQL 17.12（`--enable-cassert --enable-coverage`），用 SQLsmith 生成随机 SELECT 跑了约 26 分钟（两轮），lcov 统计覆盖率。之后又做了 A/B/A′ 对照和 4 轮重复实验。

| 实验 | 分支覆盖率 | 行覆盖率 | 函数覆盖率 |
|---|---:|---:|---:|
| 主实验（两轮，约 26 分钟） | 24.75% | 34.25% | 45.62% |
| A：基础 schema + 1 实例（480 秒） | 22.15% | 30.75% | 41.52% |
| A′：基础 schema + 2 实例（480 秒） | 22.82% | 31.88% | 43.08% |
| B：富 schema + 2 实例（480 秒） | 23.22% | 32.50% | 43.67% |

主实验两轮都没有 TRAP 断言失败。B 比 A 高 1.08 个百分点；A′ 对照把其中约 0.67 归到并发、约 0.40 归到 schema。4 轮重复实验（每轮 300 秒）A′ 平均 21.09%，B 22.71%，两轮 B 都高于 A′。

![分支覆盖率前 10 个文件](数据/branch_top.png)

## 复现

Linux：

```bash
bash 代码/00_setup.sh
bash 代码/01_start_db.sh
bash 代码/02_run_fuzz.sh 1 sqlsmith
bash 代码/03_collect.sh
python3 代码/04_tables.py coverage.info 数据/
```

Windows 下我用 `代码/build_ucrt.sh` 编译，`代码/run_fuzz.sh` 建库跑测，`代码/ab_*.sh` 做对照实验。

采覆盖率之前必须先停库（gcov 计数要等进程退出才完整落盘）；服务端要用 `--enable-cassert` 构建；`initdb` 加 `--auth=trust`；SQLsmith 默认拿进程号当随机种子，每次结果不固定。
