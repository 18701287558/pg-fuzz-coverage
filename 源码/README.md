# 源码说明

本次作业的被测对象（PostgreSQL 17.12）和查询生成器（SQLsmith）都是上游开源项目，**实际改动的源码只有 SQLsmith 的两个文件**（差异见 `代码/sqlsmith-pg-catalog-filter.patch`）：

- `postgres.cc`：读 `pg_catalog` 时过滤掉 `anyrange`、`anymultirange`、`anyenum`、`cstring`、`unknown` 这些伪类型（生成器自测报错率从 48% 降到 17%）
- `log.cc`：Windows 下补 `winsock2.h` 头文件（编过即可，逻辑没改）

这里是打了上述改动的 SQLsmith 源码快照，上游 commit `146e8a5`，共 47 个文件。`sqlsmith/` 内含 LICENSE（COPYING）。

PostgreSQL 17.12 是上游原版（`REL_17_STABLE` 分支），**没有改过它的源码**，因此未放入仓库（约 300 MB）。按 `代码/00_setup.sh` 里的 `git clone --depth 1 --branch REL_17_STABLE https://github.com/postgres/postgres.git` 可取得同一版本。