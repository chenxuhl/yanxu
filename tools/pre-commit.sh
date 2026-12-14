#!/bin/sh
# 言序 pre-commit：编码完整性 + 排版刻度门 + analyze PASS 门
# 安装：python3 tools/install-hooks.py（或直接把本文件复制为 .git/hooks/pre-commit）
PY=$(command -v python3 || command -v python)
"$PY" tools/check_utf8.py || exit 1

# 排版纪律：页面/组件禁止裸 fontSize 与裸 w700（刻度唯一来源 AppTypography）
"$PY" tools/check_typography.py || exit 1

# guardrail：analyze 零 error 且零 warning 才放行（与 CI --no-fatal-infos 等强，
# 2026-12-08：此前只拦 error，warning 过本地门挂 CI，PR #10 两轮往返的根因）
if command -v flutter >/dev/null 2>&1; then
  flutter analyze 2>&1 | grep -E "^\s+(error|warning) -" && {
    echo "[REJECT] flutter analyze 有 error/warning（CI 同标准，warning 也挂）"
    exit 1
  }
fi

# 深色模式纪律：AppColors 静态实例直引只允许 app_colors.dart 与 main.dart（主题构建），
# 页面/组件一律 context.palette（随主题切换；静态直引会亮色钉死暗屏）
if grep -rn "AppColors\." lib --include="*.dart" | grep -v "app_colors.dart\|main.dart" | grep -q .; then
  echo "[REJECT] 页面直引 AppColors 静态实例，改用 context.palette（深色模式轮纪律）"
  grep -rn "AppColors\." lib --include="*.dart" | grep -v "app_colors.dart\|main.dart"
  exit 1
fi
exit 0
