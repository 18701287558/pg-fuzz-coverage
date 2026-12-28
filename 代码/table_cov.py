#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
把 lcov .info 覆盖率数据汇总成报告表格 + 分支覆盖 Top 图。
用法: python3 table_cov.py cov.info <输出目录> [源码根目录]
"""
import json
import os
import sys

FONT_CANDIDATES = [
    r"C:\Windows\Fonts\arial.ttf",
    r"C:\Windows\Fonts\msyh.ttc",
    "/ucrt64/share/fonts/dejavu/DejaVuSans.ttf",
    "/usr/share/fonts/dejavu/DejaVuSans.ttf",
]


def parse_info(path, src_root):
    files = {}
    cur = None
    with open(path, encoding="utf-8", errors="replace") as f:
        for line in f:
            line = line.strip()
            if line.startswith("SF:"):
                p = line[3:].replace("\\", "/")
                if src_root and p.lower().startswith(src_root.lower()):
                    p = "./" + p[len(src_root):].lstrip("/")
                cur = {"file": p, "lf": 0, "lh": 0, "brf": 0, "brh": 0, "fnf": 0, "fnh": 0}
                files[p] = cur
            elif cur is None:
                continue
            elif line.startswith("LF:"):
                cur["lf"] = int(line[3:] or 0)
            elif line.startswith("LH:"):
                cur["lh"] = int(line[3:] or 0)
            elif line.startswith("BRF:"):
                cur["brf"] = int(line[4:] or 0)
            elif line.startswith("BRH:"):
                cur["brh"] = int(line[4:] or 0)
            elif line.startswith("FNF:"):
                cur["fnf"] = int(line[4:] or 0)
            elif line.startswith("FNH:"):
                cur["fnh"] = int(line[4:] or 0)
    return list(files.values())


def pct(hit, found):
    return (100.0 * hit / found) if found else 0.0


def load_font(size):
    try:
        from PIL import ImageFont
        for p in FONT_CANDIDATES:
            if os.path.exists(p):
                try:
                    return ImageFont.truetype(p, size)
                except Exception:
                    continue
        return ImageFont.load_default()
    except Exception:
        return None


def draw_chart(rows, out_png):
    try:
        from PIL import Image, ImageDraw
    except Exception:
        print("Pillow not available, skip chart")
        return
    font = load_font(28)
    small = load_font(24)
    top = rows[:12]
    if not top:
        return
    W, H = 1600, 140 + 60 * len(top) + 40
    img = Image.new("RGB", (W, H), "white")
    d = ImageDraw.Draw(img)
    d.text((40, 20), "Branch coverage by file (SQLsmith session)", fill="black", font=font)
    maxw = W - 620
    for i, r in enumerate(top):
        y = 90 + i * 60
        name = r["file"].split("/")[-1]
        if len(name) > 40:
            name = name[:38] + ".."
        p = pct(r["brh"], r["brf"])
        d.text((40, y + 12), name, fill="black", font=small)
        w = int(maxw * p / 100.0)
        d.rectangle([560, y + 6, 560 + maxw, y + 40], outline="gray", fill="#eeeeee")
        d.rectangle([560, y + 6, 560 + w, y + 40], outline="black", fill="#3b7dd8")
        d.text((560 + maxw + 20, y + 12), f"{p:5.1f}%  ({r['brh']}/{r['brf']})", fill="black", font=small)
    img.save(out_png)
    print("chart written:", out_png)


def main():
    info = sys.argv[1]
    outdir = sys.argv[2]
    src_root = sys.argv[3] if len(sys.argv) > 3 else ""
    files = parse_info(info, src_root)
    files = [f for f in files if f["lf"] > 0 or f["brf"] > 0]
    files.sort(key=lambda f: f["brf"], reverse=True)

    lf = sum(f["lf"] for f in files)
    lh = sum(f["lh"] for f in files)
    brf = sum(f["brf"] for f in files)
    brh = sum(f["brh"] for f in files)
    fnf = sum(f["fnf"] for f in files)
    fnh = sum(f["fnh"] for f in files)

    os.makedirs(outdir, exist_ok=True)
    lines = []
    lines.append("# 覆盖率汇总（SQLsmith 模糊测试，PostgreSQL 17）\n")
    lines.append("| 指标 | 命中 | 总数 | 覆盖率 |")
    lines.append("|---|---|---|---|")
    lines.append(f"| 分支 (branch) | {brh} | {brf} | **{pct(brh, brf):.1f}%** |")
    lines.append(f"| 行 (line) | {lh} | {lf} | {pct(lh, lf):.1f}% |")
    lines.append(f"| 函数 (function) | {fnh} | {fnf} | {pct(fnh, fnf):.1f}% |")
    lines.append("")
    lines.append("## 分支覆盖 Top 文件（按分支总数）\n")
    lines.append("| # | 文件 | 分支% | 分支(命中/总数) | 行% |")
    lines.append("|---|---|---|---|---|")
    for i, r in enumerate(files[:15], 1):
        lines.append(
            "| {} | `{}` | {:.1f}% | {}/{} | {:.1f}% |".format(
                i, r["file"], pct(r["brh"], r["brf"]), r["brh"], r["brf"], pct(r["lh"], r["lf"])
            )
        )
    md = "\n".join(lines) + "\n"
    with open(os.path.join(outdir, "coverage_summary.md"), "w", encoding="utf-8") as f:
        f.write(md)
    print(md[:1200])
    draw_chart(files, os.path.join(outdir, "branch_top.png"))

    summary = {
        "branches": {"hit": brh, "found": brf, "percent": round(pct(brh, brf), 2)},
        "lines": {"hit": lh, "found": lf, "percent": round(pct(lh, lf), 2)},
        "functions": {"hit": fnh, "found": fnf, "percent": round(pct(fnh, fnf), 2)},
    }
    with open(os.path.join(outdir, "coverage_summary.json"), "w", encoding="utf-8") as f:
        json.dump(summary, f, ensure_ascii=False, indent=2)


if __name__ == "__main__":
    main()
