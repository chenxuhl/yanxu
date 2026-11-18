#!/bin/sh
# 言序 pre-commit：编码完整性 + analyze/test PASS 门
# 安装：sh tools/install-hooks.sh（或直接把本文件复制为 .git/hooks/pre-commit）
python tools/check_utf8.py || exit 1

# guardrail：analyze 零 error 才放行（tests 在 CI/发版跑，pre-commit 保持快）
if command -v flutter >/dev/null 2>&1; then
  flutter analyze 2>&1 | grep -E "^\s+error -" && {
    echo "[REJECT] flutter analyze 有 error"
    exit 1
  }
fi
exit 0
