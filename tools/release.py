# 言序标准发版脚本：构建 -> 标准命名 -> (可选)发布 GitHub Release
# 用法：
#   python tools/release.py            # 构建并命名 yanxu-v{version}-arm64-v8a.apk（分 ABI 瘦身）
#   python tools/release.py --publish  # 构建后调用 gh 发版（tag v{version}）
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def run(cmd: str, **kw):
    print(f"> {cmd}")
    return subprocess.run(cmd, shell=True, cwd=ROOT, check=True, **kw)


def main():
    pubspec = (ROOT / "pubspec.yaml").read_text(encoding="utf-8")
    version = re.search(r"^version:\s*(\S+)", pubspec, re.M).group(1)
    name = version.split("+")[0]
    apk_dir = ROOT / "build" / "app" / "outputs" / "flutter-apk"
    dst = apk_dir / f"yanxu-v{name}-arm64-v8a.apk"

    run("flutter build apk --release --split-per-abi")
    run(f'copy "{apk_dir / "app-arm64-v8a-release.apk"}" "{dst}"')

    size_mb = dst.stat().st_size / 1e6
    print(f"[ok] {dst.name} ({size_mb:.1f} MB)")

    if "--publish" in sys.argv:
        notes = input("Release notes (一行): ") or f"yanxu v{name}"
        # notes 走 UTF-8 临时文件（--notes-file）：曾因管道咄入的 UTF-8 被 input() 按 GBK
        # 解码（PYTHONIOENCODING 未设的老进程）而双重乱码；文件路径对控制台编码免疫
        notes_file = ROOT / "build" / "release_notes.txt"
        notes_file.write_text(notes, encoding="utf-8")
        run(f'gh release create v{name} "{dst}" --title "言序 v{name}" --notes-file "{notes_file}"')
        # 发版标记：干净树也留 chore 提交（--allow-empty），否则 publish 最后一步必炸
        run("git add -A && git commit --allow-empty -m "
            f'"chore: 发布 v{name}" && git push')


if __name__ == "__main__":
    main()
