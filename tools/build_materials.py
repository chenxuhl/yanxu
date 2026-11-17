# -*- coding: utf-8 -*-
"""言序素材管线：assets_src/texts/<分类>/*.txt -> assets/materials.json

目录名即分类。txt 格式：
  第1行：标题
  第2行：作者
  第3行（可选）：!pinyin 开头的行，列出需要标音的字词，如 "!pinyin 翼轸(yì zhěn) 睢(suī)"
  之后：正文（含空行分段）

用法：
  python tools/build_materials.py       # 生成 JSON（纯文本，无音频）
  python tools/build_materials.py --tts # 额外生成 Edge TTS 示范音频到 assets/audio/（当前 App 不打包）
"""
import asyncio
import json
import re
import sys
from pathlib import Path

from pypinyin import lazy_pinyin, Style

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "assets_src" / "texts"
OUT_JSON = ROOT / "assets" / "materials.json"
OUT_AUDIO = ROOT / "assets" / "audio"
VOICE = "zh-CN-YunxiNeural"

# 分句：按中文句末标点切；句内 ≤40 字不再切
SENT_SPLIT = re.compile(r"(?<=[。！？；])")
SUB_SPLIT = re.compile(r"(?<=[，、：])")

# ponytail: 用 GB2312 一级字库（3755 常用字）当白名单，二级字库也算生僻；
# 要更严就换《通用规范汉字表》一级
def is_rare(ch: str) -> bool:
    try:
        b = ch.encode("gb2312")
    except UnicodeEncodeError:
        return True
    return b[0] >= 0xD8  # 二级字库区：B0-D7 为一级常用


def annotate(body: str, manual: dict[str, str]) -> str:
    """给生僻字标注拼音。manual 优先（手工指定读音），否则 pypinyin 自动。"""
    out = []
    i = 0
    while i < len(body):
        # 手工词条匹配（长词优先）
        hit = None
        for word in sorted(manual, key=len, reverse=True):
            if body.startswith(word, i):
                hit = word
                break
        if hit:
            out.append(f"{hit}({manual[hit]})")
            i += len(hit)
            continue
        ch = body[i]
        out.append(ch)
        if "一" <= ch <= "鿿" and is_rare(ch):
            py_list = lazy_pinyin(ch, style=Style.TONE)
            out.append(f"({py_list[0]})")
        i += 1
    return "".join(out)


def parse_txt(path: Path) -> dict | None:
    lines = path.read_text(encoding="utf-8").strip().splitlines()
    if len(lines) < 3:
        print(f"[skip] {path.name}: 格式不符（需标题/作者/正文）")
        return None
    title, author = lines[0].strip(), lines[1].strip()
    manual_pinyin = {}
    idx = 2
    if lines[idx].strip().startswith("!pinyin"):
        # 手工指定读音：!pinyin 字(拼音) 字(拼音)
        for m in re.finditer(r"([一-鿿]+)\(([^)]+)\)", lines[idx]):
            manual_pinyin[m.group(1)] = m.group(2)
        idx += 1
    body = "\n".join(l.strip() for l in lines[idx:] if l.strip())
    if not body:
        print(f"[skip] {path.name}: 正文为空")
        return None
    return {"id": path.stem, "title": title, "author": author, "body": body,
            "category": path.parent.name,
            "annotated": annotate(body, manual_pinyin), "sentences": split_sentences(body)}


def split_sentences(body: str) -> list[str]:
    body = body.replace("\r\n", "\n")
    body = re.sub(r"\n+", "", body)
    out = []
    for s in SENT_SPLIT.split(body):
        s = s.strip()
        if not s:
            continue
        if len(s) > 40:
            for sub in SUB_SPLIT.split(s):
                sub = sub.strip()
                if sub:
                    out.append(sub)
        else:
            out.append(s)
    return out


def tts_text(m: dict) -> str:
    """TTS 朗读文本：连续化 + 手工拼音修正多音字（用汉字+空格拼音引导）。"""
    text = re.sub(r"\s*\n\s*", "", m["body"])
    return text


async def gen_audio(mid: str, text: str, force: bool) -> bool:
    mp3 = OUT_AUDIO / f"{mid}.mp3"
    if mp3.exists() and not force:
        return False
    try:
        comm = edge_tts.Communicate(text, VOICE)
        await comm.save(str(mp3))
        return True
    except Exception as e:
        print(f"[tts-fail] {mid}: {e}")
        return False


async def main(with_tts: bool):
    if with_tts:
        import edge_tts
        globals()["edge_tts"] = edge_tts
        OUT_AUDIO.mkdir(parents=True, exist_ok=True)
    materials = []
    for path in sorted(SRC.glob("*/*.txt")):  # 一级子目录 = 分类
        m = parse_txt(path)
        if m:
            materials.append(m)
    if with_tts:
        for m in materials:
            if await gen_audio(m["id"], tts_text(m), False):
                print(f"[tts] {m['id']} ok")
    OUT_JSON.parent.mkdir(parents=True, exist_ok=True)
    OUT_JSON.write_text(
        json.dumps({"version": 1, "materials": materials}, ensure_ascii=False, indent=1),
        encoding="utf-8")
    print(f"[done] {len(materials)} 篇 -> {OUT_JSON}")


if __name__ == "__main__":
    asyncio.run(main(with_tts="--tts" in sys.argv))
