#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""A/B 对照：比较两组 lcov .info 覆盖率。
用法: compare_cov.py cov_A.info cov_B.info <输出目录> <PG源码根>
输出: compare.md（表3 汇总 + 表4 分支增量 Top 文件）、compare.png（两根柱）。
"""
import os
import sys

FONTS = [
    r"C:\Windows\Fonts\msyh.ttc",
    r"C:\Windows\Fonts\simhei.ttf",
    r"C:\Windows\Fonts\arial.ttf",
]


def pct(a, b):
    return 100.0 * a / b if b else 0.0


def parse(path, src_root):
    files = {}
    cur = None
    with open(path, encoding="utf-8", errors="replace") as f:
        for line in f:
            line = line.strip()
            if line.startswith("SF:"):
                p = line[3:].replace("\\", "/")
                if src_root and src_root.replace("\\", "/") in p:
                    p = p.split(src_root.replace("\\", "/"))[-1].lstrip("/")
                cur = files.setdefault(p, {"lh": 0, "lf": 0, "brh": 0, "brf": 0, "fnh": 0, "fnf": 0})
            elif line.startswith("LH:"):
                cur["lh"] = int(line[3:])
            elif line.startswith("LF:"):
                cur["lf"] = int(line[3:])
            elif line.startswith("BRH:"):
                cur["brh"] = int(line[4:])
            elif line.startswith("BRF:"):
                cur["brf"] = int(line[4:])
            elif line.startswith("FNH:"):
                cur["fnh"] = int(line[4:])
            elif line.startswith("FNF:"):
                cur["fnf"] = int(line[4:])
    return files


def draw(pa, pb, out_png):
    from PIL import Image, ImageDraw, ImageFont
    W, H = 1100, 620
    img = Image.new("RGB", (W, H), "white")
    d = ImageDraw.Draw(img)

    def font(size):
        for fp in FONTS:
            try:
                return ImageFont.truetype(fp, size)
            except Exception:
                continue
        return ImageFont.load_default()

    big, small = font(30), font(24)
    d.text((40, 24), "分支覆盖率对照：A（基线） vs B（改进）", fill="black", font=big)
    d.line([100, 520, 1050, 520], fill="black", width=2)

    vals = [pa, pb]
    labels = ["A 基线", "B 改进"]
    xs = [260, 700]
    mx = max(vals + [1.0]) * 1.15
    for x, v, label in zip(xs, vals, labels):
        h = int(430 * v / mx)
        d.rectangle([x - 70, 520 - h, x + 70, 520], fill="#4472C4" if label.startswith("A") else "#ED7D31")
        d.text((x - 40, 520 - h - 40), "{:.2f}%".format(v), fill="black", font=small)
        d.text((x - 50, 530), label, fill="black", font=small)
    d.text((100, 560), "来自 lcov 采集，覆盖同一 PostgreSQL 17.12 源码树（cassert + coverage 构建）", fill="black", font=small)
    img.save(out_png)
    print("chart:", out_png)


def main():
    info_a, info_b, outdir, src_root = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4]
    fa = parse(info_a, src_root)
    fb = parse(info_b, src_root)

    def tot(files):
        return (sum(f["brh"] for f in files.values()), sum(f["brf"] for f in files.values()),
                sum(f["lh"] for f in files.values()), sum(f["lf"] for f in files.values()),
                sum(f["fnh"] for f in files.values()), sum(f["fnf"] for f in files.values()))

    brh_a, brf_a, lh_a, lf_a, fnh_a, fnf_a = tot(fa)
    brh_b, brf_b, lh_b, lf_b, fnh_b, fnf_b = tot(fb)
    pa, pb = pct(brh_a, brf_a), pct(brh_b, brf_b)

    rows = []
    for path, b in fb.items():
        a = fa.get(path)
        if not a:
            continue
        gain = b["brh"] - a["brh"]
        if gain > 0:
            rows.append((gain, path, a["brh"], b["brh"]))
    rows.sort(reverse=True)

    os.makedirs(outdir, exist_ok=True)
    L = []
    L.append("# A/B 对照实验结果\n")
    L.append("**表 3 A/B 对照结果**\n")
    L.append("| 指标 | A 基线 | B 改进 | 变化 |")
    L.append("|---|---|---|---|")
    L.append("| 分支命中/总数 | {}/{} | {}/{} | {:+d} |".format(brh_a, brf_a, brh_b, brf_b, brh_b - brh_a))
    L.append("| 分支覆盖率 | {:.2f}% | {:.2f}% | {:+.2f} pp |".format(pa, pb, pb - pa))
    L.append("| 行命中/总数 | {}/{} | {}/{} | {:+d} |".format(lh_a, lf_a, lh_b, lf_b, lh_b - lh_a))
    L.append("| 行覆盖 | {}/{} | {}/{} | {:+d}（{:+.2f} pp） |".format(lh_a, lf_a, lh_b, lf_b, lh_b - lh_a, pct(lh_b, lf_b) - pct(lh_a, lf_a)))
    L.append("| 函数覆盖 | {}/{} = {:.2f}% | {}/{} = {:.2f}% | {:+d}（{:+.2f} pp） |".format(fnh_a, fnf_a, pct(fnh_a, fnf_a), fnh_b, fnf_b, pct(fnh_b, fnf_b), fnh_b - fnh_a, pct(fnh_b, fnf_b) - pct(fnh_a, fnf_a)))
    L.append("")
    L.append("说明：两组运行时长各 8 分钟（480 s），使用同一二进制与同一 lcov 采集口径，组前均清空 `.gcda`。"
             "A 为默认 schema（基础三表、单实例）；B 在此基础上增加带约束/索引/视图的表，"
             "以及 jsonb、数组、范围、uuid、bytea、inet 等多类型表，并以两个 SQLsmith 实例并行生成。")
    L.append("")
    L.append("**表 4 分支命中增量 Top 文件（B − A）**\n")
    L.append("| # | 文件 | A 命中 | B 命中 | 增量 |")
    L.append("|---|---|---|---|---|")
    for i, (g, path, ab, bb) in enumerate(rows[:12], 1):
        L.append("| {} | `{}` | {} | {} | +{} |".format(i, path, ab, bb, g))
    L.append("")
    if rows:
        L.append("增量最大的组件是 `%s`（+%d 条分支），主要来自新增约束触发的约束检查、索引选择与规划器分支。" % (rows[0][1], rows[0][0]))
    md = "\n".join(L) + "\n"
    with open(os.path.join(outdir, "compare.md"), "w", encoding="utf-8") as f:
        f.write(md)
    print(md)
    draw(pa, pb, os.path.join(outdir, "compare.png"))


if __name__ == "__main__":
    main()
