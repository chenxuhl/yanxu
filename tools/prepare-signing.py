#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""准备签名凭据（本地构建用）：读 android/key.properties（不入库），
把 storeFile/storePassword/keyAlias/keyPassword 注入 gradle 可见的位置。

用法：python3 tools/prepare-signing.py   # 在 flutter build 之前跑一次
原理：把四个值写进 android/gradle-signing.properties（不入库），
build.gradle.kts 经本地 gradle.properties include 该文件读取。
"""
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
KEY = ROOT / "android" / "key.properties"
OUT = ROOT / "android" / "gradle-signing.properties"

MAPPING = {
    "storeFile": "yanxuStoreFile",
    "storePassword": "yanxuStorePassword",
    "keyAlias": "yanxuKeyAlias",
    "keyPassword": "yanxuKeyPassword",
}

if not KEY.exists():
    print(f"[skip] {KEY} 不存在——release 将回退 debug 签名")
    sys.exit(0)

props = {}
for line in KEY.read_text(encoding="utf-8").splitlines():
    line = line.strip()
    if not line or line.startswith("#") or "=" not in line:
        continue
    k, _, v = line.partition("=")
    props[k.strip()] = v.strip()

missing = [k for k in MAPPING if k not in props]
if missing:
    print(f"[skip] key.properties 缺字段：{missing}")
    sys.exit(0)

lines = [f"{MAPPING[k]}={props[k]}" for k in MAPPING]
OUT.write_text("\n".join(lines) + "\n", encoding="utf-8")
print(f"[ok] {OUT.name} 已生成（不入库）")
