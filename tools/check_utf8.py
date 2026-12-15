# -*- coding: utf-8 -*-
"""pre-commit 检查：暂存的文本文件必须是合法 UTF-8。

背景：PowerShell 管道（Get-Content | -replace | Set-Content）曾两次无声毁坏
含中文的 .dart 文件（按 ANSI 重编码产出乱码）。本脚本在提交前拦截。

用法（.git/hooks/pre-commit 调用）：
  python tools/check_utf8.py          # 检查暂存文件；非法 UTF-8 退出码 1
  python tools/check_utf8.py --all    # 检查全部跟踪文件（CI 用；无暂存区）
"""
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
# 二进制/生成物扩展名不查
SKIP_EXT = {".png", ".jpg", ".jpeg", ".webp", ".ico", ".db", ".mp3", ".m4a",
            ".jar", ".bin", ".lock", ".keystore", ".jks"}


def staged_files():
    out = subprocess.run(
        ["git", "diff", "--cached", "--name-only", "--diff-filter=ACM"],
        cwd=ROOT, capture_output=True, text=True, encoding="utf-8")
    return [f for f in out.stdout.splitlines() if f.strip()]


def tracked_files():
    out = subprocess.run(
        ["git", "ls-files"],
        cwd=ROOT, capture_output=True, text=True, encoding="utf-8")
    return [f for f in out.stdout.splitlines() if f.strip()]


def main():
    files = tracked_files() if "--all" in sys.argv else staged_files()
    bad = []
    for f in files:
        p = Path(f)
        if p.suffix.lower() in SKIP_EXT or not p.exists():
            continue
        try:
            data = p.read_bytes()
            data.decode("utf-8")
            # BOM 也是隐患（工具链混用会抖）
            if data.startswith(b"\xef\xbb\xbf"):
                bad.append(f"{f}: 带 UTF-8 BOM")
        except UnicodeDecodeError as e:
            bad.append(f"{f}: 非法 UTF-8 ({e})")
    if bad:
        print("[REJECT] 以下文件编码非法（常见原因：PowerShell 管道重写中文文件）：")
        for b in bad:
            print("  " + b)
        print("修复：git checkout -- <文件> 后用 Edit 工具或 python 重做改动")
        sys.exit(1)
    print("[ok] utf-8")


if __name__ == "__main__":
    main()
