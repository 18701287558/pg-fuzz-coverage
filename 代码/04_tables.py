#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""把 gcovr 的 cov.json 变成报告可直接用的表格和柱状图。

用法:
    python3 04_tables.py                 # 读 ./cov.json，写到 ./report/
    python3 04_tables.py cov.json report 15
"""
import csv
import json
import os
import sys


def num(d, *keys, default=0):
    for k in keys:
        if k in d and d[k] is not None:
            return d[k]
    return default


def pct(cov, tot):
    return (100.0 * cov / tot) if tot else 0.0


def _totals(path):
    with open(path, encoding="utf-8-sig") as fh:
        d = json.load(fh)
    return {
        "branch": (num(d, "branch_covered"), num(d, "branch_total")),
        "line": (num(d, "line_covered"), num(d, "line_total")),
        "per_file": {f.get("filename", ""): num(f, "branch_covered")
                     for f in d.get("files", [])},
    }


def write_compare(base_dir, outdir):
    """A/B 对照：cov_A.json vs cov_B.json → report/compare.md（两个都在才写）"""
    pa = os.path.join(base_dir, "cov_A.json")
    pb = os.path.join(base_dir, "cov_B.json")
    if not (os.path.exists(pa) and os.path.exists(pb)):
        return
    a, b = _totals(pa), _totals(pb)
    ab = lambda t: "{}/{}".format(t[0], t[1])
    ap = lambda t: "{:.1f}%".format(pct(*t))

    rows = []
    for f in set(a["per_file"]) | set(b["per_file"]):
        ca, cb = a["per_file"].get(f, 0), b["per_file"].get(f, 0)
        if cb != ca:
            rows.append((cb - ca, f, ca, cb))
    rows.sort(reverse=True)

    lines = [
        "### 表 3 对照实验：组 A（基线） vs 组 B（改进）",
        "",
        "| 指标 | 组 A 基线 | 组 B 改进 | 变化 |",
        "|---|---:|---:|---:|",
        "| 分支覆盖 | {} ({}) | {} ({}) | {:+d} |".format(
            ab(a["branch"]), ap(a["branch"]), ab(b["branch"]), ap(b["branch"]),
            b["branch"][0] - a["branch"][0]),
        "| 行覆盖 | {} ({}) | {} ({}) | {:+d} |".format(
            ab(a["line"]), ap(a["line"]), ab(b["line"]), ap(b["line"]),
            b["line"][0] - a["line"][0]),
        "",
        "### 表 4 分支覆盖增量排名（B - A，只列有变化的文件）",
        "",
        "| # | 文件 | A | B | Δ |",
        "|---:|---|---:|---:|---:|",
    ]
    for i, (d, f, ca, cb) in enumerate(rows[:15], 1):
        lines.append("| {} | `{}` | {} | {} | {:+d} |".format(i, f, ca, cb, d))
    if not rows:
        lines.append("| - | 无差异 | - | - | 0 |")
    lines.append("")

    md = os.path.join(outdir, "compare.md")
    with open(md, "w", encoding="utf-8") as fh:
        fh.write("\n".join(lines))
    print("\n".join(lines))
    print("已写入 {}".format(md))


def main():
    try:  # Windows 控制台是 GBK，遇到非 GBK 字符不要让程序崩
        sys.stdout.reconfigure(errors="replace")
    except Exception:
        pass
    src = sys.argv[1] if len(sys.argv) > 1 else "cov.json"
    outdir = sys.argv[2] if len(sys.argv) > 2 else "report"
    top = int(sys.argv[3]) if len(sys.argv) > 3 else 15
    os.makedirs(outdir, exist_ok=True)

    with open(src, encoding="utf-8-sig") as fh:
        data = json.load(fh)
    files = data.get("files", [])

    lc, lt = num(data, "line_covered"), num(data, "line_total")
    bc, bt = num(data, "branch_covered"), num(data, "branch_total")
    fc, ft = num(data, "function_covered"), num(data, "function_total")

    rows = []
    for f in files:
        rows.append({
            "file": f.get("filename", ""),
            "branch_covered": num(f, "branch_covered"),
            "branch_total": num(f, "branch_total"),
            "line_covered": num(f, "line_covered"),
            "line_total": num(f, "line_total"),
        })
    rows.sort(key=lambda r: r["branch_covered"], reverse=True)

    lines = [
        "### 表 1 覆盖率汇总",
        "",
        "| 指标 | 已覆盖 | 总数 | 覆盖率 |",
        "|---|---:|---:|---:|",
        "| 分支 | {} | {} | {:.1f}% |".format(bc, bt, pct(bc, bt)),
        "| 行 | {} | {} | {:.1f}% |".format(lc, lt, pct(lc, lt)),
        "| 函数 | {} | {} | {:.1f}% |".format(fc, ft, pct(fc, ft)),
        "",
        "源码文件数：{}".format(len(files)),
        "",
        "### 表 2 分支覆盖 Top {}".format(top),
        "",
        "| # | 文件 | 覆盖分支 | 分支总数 | 分支覆盖率 |",
        "|---:|---|---:|---:|---:|",
    ]
    for i, r in enumerate(rows[:top], 1):
        lines.append(
            "| {} | `{}` | {} | {} | {:.1f}% |".format(
                i, r["file"], r["branch_covered"], r["branch_total"],
                pct(r["branch_covered"], r["branch_total"]),
            )
        )
    lines.append("")

    md_path = os.path.join(outdir, "top_files.md")
    with open(md_path, "w", encoding="utf-8") as fh:
        fh.write("\n".join(lines))

    csv_path = os.path.join(outdir, "top_files.csv")
    fields = ["file", "branch_covered", "branch_total", "line_covered", "line_total"]
    with open(csv_path, "w", newline="", encoding="utf-8-sig") as fh:
        w = csv.DictWriter(fh, fieldnames=fields)
        w.writeheader()
        w.writerows(rows[:top])

    print("\n".join(lines))
    print("已写入 {} / {}".format(md_path, csv_path))
    write_compare(os.path.dirname(src) or ".", outdir)

    try:
        from PIL import Image, ImageDraw, ImageFont
    except ImportError:
        print("未安装 Pillow，跳过柱状图（不影响表格）")
        return

    top_rows = rows[:top]
    if not top_rows:
        return
    width, row_h, left = 1100, 28, 430
    img = Image.new("RGB", (width, row_h * len(top_rows) + 60), "white")
    d = ImageDraw.Draw(img)
    try:
        font = ImageFont.truetype("DejaVuSans.ttf", 14)
    except Exception:
        font = ImageFont.load_default()
    maxv = max(r["branch_covered"] for r in top_rows) or 1
    d.text((10, 12), "Branches covered per source file (top %d)" % len(top_rows),
           fill="black", font=font)
    for i, r in enumerate(top_rows):
        y = 40 + i * row_h
        name = os.path.basename(r["file"])[:44]
        d.text((10, y + 5), name, fill="black", font=font)
        bw = int((width - left - 90) * r["branch_covered"] / maxv)
        d.rectangle([left, y + 4, left + max(bw, 1), y + row_h - 6],
                    fill=(70, 120, 190))
        d.text((left + max(bw, 1) + 6, y + 5), str(r["branch_covered"]),
               fill="black", font=font)
    png = os.path.join(outdir, "top_files.png")
    img.save(png)
    print("已写入 {}".format(png))


if __name__ == "__main__":
    main()
