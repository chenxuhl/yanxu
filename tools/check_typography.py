#!/usr/bin/env python
# 排版纪律门（2026-12-07 排版轮）：
# 1) 页面/组件禁止裸 fontSize 字面量——一律引 AppTypography 刻度
# 2) 页面/组件禁止裸 FontWeight.w700——全 app 仅 timer(56px) 刻度允许
# 白名单：app_typography.dart（刻度唯一来源）、radar_painter.dart（canvas 绘制）。
# reader_page 的 fontSize: _fontSize 是用户可调变量，非字面量，不拦。
import io
import pathlib
import re
import sys

WHITELIST = {"app_typography.dart", "radar_painter.dart"}
CHECKS = [
    (re.compile(r"fontSize:\s*\d"), "裸 fontSize 字面量（改用 AppTypography 刻度）"),
    (re.compile(r"FontWeight\.w700"), "裸 w700（仅 AppTypography.timer 允许）"),
]

bad = []
for d in ("lib/pages", "lib/widgets"):
    for p in sorted(pathlib.Path(d).glob("*.dart")):
        if p.name in WHITELIST:
            continue
        for i, line in enumerate(io.open(p, encoding="utf-8"), 1):
            for pat, msg in CHECKS:
                if pat.search(line):
                    bad.append(f"{p}:{i}: {msg}: {line.strip()}")

if bad:
    print("\n".join(bad))
    print("[REJECT] 排版纪律门未过")
    sys.exit(1)
print("[ok] typography")
