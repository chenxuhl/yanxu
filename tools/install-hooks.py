# -*- coding: utf-8 -*-
"""安装 git hooks：pre-commit。
幂等：重复运行只覆盖更新。
"""
import shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
dst = ROOT / ".git" / "hooks" / "pre-commit"
src = ROOT / "tools" / "pre-commit.sh"
shutil.copyfile(src, dst)
dst.chmod(0o755)
print(f"[ok] installed {dst}")
