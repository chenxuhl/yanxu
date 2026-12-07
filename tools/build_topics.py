# -*- coding: utf-8 -*-
"""言序话题题库生成：经典种子（人工编写，零依赖可直接跑）+ 可选 LLM 扩充 + 热榜保鲜批。

用法：
  python tools/build_topics.py            # 经典种子直出（无需 key；自动保留现有热榜批）
  SILICONFLOW_API_KEY=sk-... python tools/build_topics.py --llm-expand
                                         # LLM 按类补足到 25 道并生成 hint
  SILICONFLOW_API_KEY=sk-... python tools/build_topics.py --hot
                                         # 抓 60s API 微博/知乎热榜 → LLM 过滤改写 →
                                         # 时事观点类新一批保鲜题（IDEAS ②轮，每批≤5 保 2 批）
  python tools/build_topics.py --hot --dry-run   # 只抓榜拼 prompt 不调 LLM（无 key 可验）
  python tools/build_topics.py --self-test       # 纯逻辑自检（轮换/替换/去重），不写文件

产物：assets/topics.json（parseTopics schema：id/category/title/timeLimitSec/hint/primaryDim/subDims）
幂等：按 id 去重；热榜题 id 带 yyyyMMdd 批次日期，无 flag 重建不丢批，同日重跑替换当日批。
"""
import json
import os
import re
import sys
from datetime import date
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "assets" / "topics.json"
CATEGORIES = ["时事观点", "人生哲思", "职场成长", "面试模拟"]

# ---- 题目标签（GLOSSARY「题目标签」2026-12-03 定案 Q13/Q15）----
# 六角中 AI 打分四角。规则（2026-12-03 逐题标定，例外显式列出）：
#   时事观点/人生哲思：观点评价与人生叙事 → 主 内容深度
#   职场成长「怎么办/流程」 → 主 结构清晰；说服/让意见被听见 → 主 感染力
#   面试 STAR 经历题 → 主 内容深度；观点/规划题 → 主 结构清晰；
#   压力/突发应对 → 主 应变力；需要打动面试官的 → 主 感染力
DIMS = {"结构清晰", "内容深度", "应变力", "感染力"}

CATEGORY_DEFAULT_TAGS = {
    "时事观点": ("内容深度", "结构清晰"),
    "人生哲思": ("内容深度", "感染力"),
    "职场成长": ("结构清晰", "内容深度"),
    "面试模拟": ("结构清晰", "内容深度"),
}

# 例外清单：id → (主练, 次练)。其余按 CATEGORY_DEFAULT_TAGS。
TAG_OVERRIDES = {
    "car-004": ("感染力", "结构清晰"),   # 如何优雅地说不：让对方接受拒绝
    "car-005": ("感染力", "结构清晰"),   # 开会让意见被听见：赢得听众
    "car-011": ("感染力", "内容深度"),   # 没权力推动事情：说服与影响
    "int-001": ("结构清晰", "感染力"),   # 自我介绍：亮点组织为先
    "int-002": ("内容深度", "感染力"),   # 优缺点：真实自我认知
    "int-004": ("内容深度", "结构清晰"), # STAR：失败项目
    "int-005": ("内容深度", "结构清晰"), # STAR：冲突解决
    "int-008": ("内容深度", "结构清晰"), # STAR：主动承担
    "int-009": ("应变力", "结构清晰"),   # 压力面试：薪资期望
    "int-011": ("内容深度", "结构清晰"), # STAR：数据分析
    "int-012": ("应变力", "结构清晰"),   # 领导决定错了：突发应对
    "int-014": ("感染力", "结构清晰"),   # 说服经历：打动对方
    "int-016": ("内容深度", "感染力"),   # 最近在学什么：热情呈现
    "int-017": ("内容深度", "结构清晰"), # STAR：时间紧交付
    "int-018": ("结构清晰", "应变力"),   # 最难的会是什么：临场组织
    "int-019": ("感染力", "应变力"),     # 反问环节：留下印象
    "int-020": ("内容深度", "感染力"),   # 成就感时刻：动人叙述
}

# ---- 经典种子（人工编写；id 前缀 cur/phi/car/int 对应四类）----
SEEDS = {
    "时事观点": [
        ("你怎么看远程办公和坐班制？", 180, "效率、协作、管理与信任"),
        ("AI 会取代人类的哪些工作？你如何自救？", 180, "被替代的边界、人的独特价值"),
        ("「内卷」和正常竞争的区别是什么？", 180, "存量博弈、增量创造"),
        ("年轻人该不该「躺平」？", 180, "成本收益、价值观、第三条路"),
        ("碎片化信息让人变聪明还是变浅薄？", 180, "深度阅读、系统化思考"),
        ("网红经济是泡沫还是趋势？", 180, "注意力经济、长期价值"),
        ("超前消费是自由还是陷阱？", 180, "信用工具、欲望管理"),
        ("学历和能力哪个更重要？谈谈你的观察", 180, "信号价值、实践检验"),
        ("「断亲」现象：为什么年轻人不爱走亲戚了？", 180, "社会结构、情感成本"),
        ("做「全职儿女」是啃老还是新职业？", 180, "家庭协作、社会评价"),
        ("算法推荐让我们看到更大的世界还是更小的茧房？", 180, "信息茧房、主动破圈"),
        ("一边上班一边搞副业，是清醒还是内耗？", 180, "主业价值、风险分散"),
        ("「退货自由」是消费者权益还是商家灾难？", 180, "规则边界、诚信成本"),
        ("预制菜进校园/餐厅，你接受吗？", 180, "透明标注、健康焦虑"),
        ("假期该「特种兵式旅游」还是彻底休息？", 180, "体验密度、恢复精力"),
        ("知识付费是真学习还是买焦虑？", 180, "知识获取路径、执行落地"),
        ("养宠物是治愈还是负担？说说你的选择逻辑", 180, "情感需求、责任边界"),
        ("你认为「数字排毒」有必要吗？", 180, "注意力主权、依赖症"),
        ("城市落户放宽，你为什么留在大城市/回老家？", 180, "机会成本、生活质量"),
        ("外卖骑手困在系统里，消费者有责任吗？", 180, "算法责任、消费选择"),
        ("「整顿职场」的 00 后是莽撞还是清醒？", 180, "权力结构、劳动权益"),
        ("直播带货主播翻车，平台该负什么责？", 180, "平台治理、信任机制"),
        ("你觉得「断舍离」适合普通人吗？", 180, "物质观、心理空间"),
        ("该不该给孩子贴「社恐」「i 人」标签？", 180, "标签化、自我认同"),
        ("养老金体系变化，年轻人该焦虑吗？", 180, "长期规划、代际公平"),
    ],
    "人生哲思": [
        ("「慢慢来，比较快」——你如何理解这句话？", 180, "长期主义、复利"),
        ("选择比努力更重要吗？", 180, "决策质量、努力兑现"),
        ("你如何定义「成功」？", 180, "外部标尺、内在尺度"),
        ("孤独是让人成长还是让人枯萎？", 180, "独处质量、连接需求"),
        ("「懂得很多道理，却过不好这一生」问题出在哪？", 180, "知行差距、刻意练习"),
        ("完美主义是动力还是枷锁？", 180, "完成大于完美"),
        ("你的人生中哪个决定塑造了今天的你？", 180, "关键节点、路径依赖"),
        ("如何面对「同辈压力」？", 180, "参照系、自己的人生时钟"),
        ("幸福是追求来的还是感受来的？", 180, "目标感、当下体验"),
        ("「走出舒适区」被说滥了，它对你意味着什么？", 180, "舒适区功能、拉伸区"),
        ("你如何看待「命运」和「自由意志」？", 180, "可控与不可控"),
        ("朋友越走越散是必然吗？", 180, "关系维护成本、缘分"),
        ("「原生家庭」能决定一个人多少？", 180, "影响不等于判决"),
        ("什么时候你意识到自己长大了？", 180, "责任时刻、身份转变"),
        ("阅读如何改变了你？", 180, "认知扩容、精神底子"),
        ("你如何与「焦虑」共处？", 180, "焦虑的功能、拆解方法"),
        ("人生需要「重启」的勇气吗？", 180, "沉没成本、归零心态"),
        ("如何活得不那么「拧巴」？", 180, "内外一致、取舍"),
        ("你对「留给自己的时间」有什么实践？", 180, "精力分配、自我投资"),
        ("失败教会你什么？", 180, "复盘、韧性"),
        ("艺术/音乐/文学对普通人有什么用？", 180, "无用之用、精神生活"),
        ("四十岁的人会对二十岁的人说什么？假装你是那个四十岁", 180, "时间视角、优先级"),
        ("「被讨厌的勇气」你有多少？", 180, "课题分离、他人期待"),
        ("如果人生是一部电影，你想要什么样的结局？", 180, "叙事自我、愿景"),
        ("你在哪些事上愿意做一个「长期主义者」？", 180, "延迟满足、复利思维"),
    ],
    "职场成长": [
        ("新人如何在团队里建立信任？", 180, "靠谱、透明、主动补位"),
        ("你如何向上管理？", 180, "对齐预期、及时同步"),
        ("跨部门协作被推诿时你怎么办？", 180, "目标共识、升级机制"),
        ("如何优雅地说「不」？", 180, "优先级、替代方案"),
        ("开会时如何让自己的意见被听见？", 180, "结构化表达、时机"),
        ("你会主动向领导汇报吗？汇报什么？", 180, "信息不对称、关键节点"),
        ("同事抢功怎么办？", 180, "事实留痕、场域选择"),
        ("工作中如何持续学习不掉队？", 180, "最小闭环、输出倒逼输入"),
        ("你如何做周报/复盘？", 180, "数据、问题、下一步"),
        ("被批评后你的反应模式是什么？", 180, "分离事实与情绪、追问细节"),
        ("如何在没权力时推动事情？", 180, "影响力、利益绑定"),
        ("你会「摸鱼」吗？如何看待工作节奏？", 180, "效率优先、可持续"),
        ("跳槽的最好时机是什么？", 180, "能力曲线、市场窗口"),
        ("如何在团队里成为一个「连接者」？", 180, "信息枢纽、乐于分享"),
        ("候选人反向提问环节，你问过什么好问题？", 180, "团队现状、成长路径"),
        ("你如何给自己定 OKR/目标？", 180, "北极星指标、拆解"),
        ("和直属领导风格不合怎么办？", 180, "翻译需求、聚焦目标"),
        ("项目临上线需求大改，你怎么处理？", 180, "影响评估、优先级谈判"),
        ("如何带一个能力比你强的下属？", 180, "授权、给舞台"),
        ("你会为工作哭吗？如何看待职场情绪？", 180, "情绪的信号价值、边界"),
        ("副业要不要让公司知道？", 180, "利益冲突、契约精神"),
        ("你的「职场贵人」是怎么遇到的？", 180, "可见度、互利"),
        ("如何在裁员传闻中安放焦虑？", 180, "可控清单、能力资产"),
        ("如果明天你晋升一级，第一件事做什么？", 180, "视角切换、杠杆点"),
    ],
    "面试模拟": [
        ("请做一个两分钟的自我介绍", 120, "与岗位匹配的经历亮点"),
        ("说说你最大的优点和缺点", 120, "真实、改进动作"),
        ("为什么离开上一家公司？", 120, "动机正当、向前看"),
        ("讲一个你失败的项目，你学到了什么？", 150, "STAR、复盘深度"),
        ("你和同事发生过冲突吗？怎么解决的？", 150, "事实、方法、结果"),
        ("为什么选择我们公司？", 120, "业务理解、动机匹配"),
        ("你的三年职业规划是什么？", 120, "能力路径、与现实衔接"),
        ("说一个你主动承担分外事的例子", 150, "STAR、主动性"),
        ("压力面试：你的薪资期望是多少？", 120, "市场锚点、弹性表达"),
        ("你如何评估自己与这个岗位的差距？", 150, "诚实、学习计划"),
        ("讲一个你用数据分析解决问题的例子", 180, "问题定义、结论落地"),
        ("如果领导的决定是错的，你怎么办？", 150, "核实、表达方式、执行"),
        ("你如何排优先级？举个例子", 150, "框架、真实场景"),
        ("讲一次你说服他人的经历", 150, "对方立场、证据、结果"),
        ("入职 30/60/90 天你会做什么？", 150, "学习期、小赢、节奏"),
        ("你最近在学什么？为什么？", 120, "学习驱动、岗位关联"),
        ("描述一次你在时间紧任务重下的交付", 180, "取舍、范围谈判"),
        ("你觉得这份工作最难的会是什么？", 150, "岗位认知、应对思路"),
        ("反问环节：你有什么要问我们的？", 120, "团队、考核、成长"),
        ("说说你最有成就感的一件事", 150, "亮点、可验证细节"),
    ],
}


def _id_prefix(cat: str) -> str:
    return {"时事观点": "cur", "人生哲思": "phi", "职场成长": "car", "面试模拟": "int"}[cat]


def build_seeds():
    topics = []
    for cat, items in SEEDS.items():
        prefix = _id_prefix(cat)
        for i, (title, sec, hint) in enumerate(items, 1):
            tid = f"{prefix}-{i:03d}"
            primary, sub = TAG_OVERRIDES.get(tid, CATEGORY_DEFAULT_TAGS[cat])
            topics.append({
                "id": tid,
                "category": cat,
                "title": title,
                "timeLimitSec": sec,
                "hint": hint,
                "primaryDim": primary,
                "subDims": sub,
            })
    return topics


def validate_tags(topics):
    """标签校验：主练必填且合法，次练分号分隔且合法。违规直接失败（宁缺不残）。"""
    bad = []
    for t in topics:
        p, s = t.get("primaryDim"), t.get("subDims")
        if p not in DIMS:
            bad.append(f"{t['id']}: 主练非法 {p!r}")
            continue
        for d in (s or "").split(","):
            if d and d not in DIMS:
                bad.append(f"{t['id']}: 次练非法 {d!r}")
    if bad:
        raise SystemExit("[tag-error]\n" + "\n".join(bad))
    from collections import Counter
    c = Counter(t["primaryDim"] for t in topics)
    print("[tags] 主练分布:", dict(c))


def llm_expand(topics):
    """可选：LLM 按类补足到 25 道 + 生成 hint。需 SILICONFLOW_API_KEY。"""
    try:
        import requests
    except ImportError:
        print("[skip] requests 未安装，跳过 LLM 扩充")
        return topics
    key = os.environ.get("SILICONFLOW_API_KEY")
    if not key:
        print("[skip] 未设置 SILICONFLOW_API_KEY，仅输出经典种子")
        return topics
    endpoint = "https://api.siliconflow.cn/v1/chat/completions"
    changed = False
    for cat in CATEGORIES:
        have = [t for t in topics if t["category"] == cat]
        n = len(have)
        if n >= 25:
            continue
        prompt = (
            f"为中文即兴表达训练出 {25 - n} 道「{cat}」类话题。要求："
            f"贴近真实表达场景、题目一句话、每题给 timeLimitSec(120 或 180)和 2~3 个词的 hint。"
            f"每题先想清楚练什么能力再打标签：primaryDim 从「结构清晰、内容深度、应变力、感染力」四选一，"
            f"subDims 从同一列表选 0~2 个，逗号分隔。"
            f"严格输出 JSON 数组，元素字段 title/timeLimitSec/hint/primaryDim/subDims。不要任何别的文字。"
        )
        try:
            r = requests.post(endpoint, headers={"Authorization": f"Bearer {key}"},
                              json={"model": "deepseek-ai/DeepSeek-V4.1-Flash",
                                    "messages": [{"role": "user", "content": prompt}],
                                    "max_tokens": 2000, "temperature": 0.8}, timeout=60)
            body = r.json()["choices"][0]["message"]["content"].strip()
            if body.startswith("```"):
                body = body.split("\n", 1)[1]
                if body.endswith("```"):
                    body = body[:-3].strip()
            arr = json.loads(body)
            prefix = _id_prefix(cat)
            for j, t in enumerate(arr, n + 1):
                topics.append({"id": f"{prefix}-{j:03d}", "category": cat,
                               "title": t["title"], "timeLimitSec": t.get("timeLimitSec", 180),
                               "hint": t.get("hint", ""),
                               "primaryDim": t.get("primaryDim", CATEGORY_DEFAULT_TAGS[cat][0]),
                               "subDims": t.get("subDims", CATEGORY_DEFAULT_TAGS[cat][1])})
            changed = True
            print(f"[llm] {cat}: +{len(arr)}")
        except Exception as e:
            print(f"[llm-fail] {cat}: {e}（保留经典种子）")
    return topics


def dedup(topics):
    seen = set()
    out = []
    for t in topics:
        if t["id"] in seen:
            continue
        seen.add(t["id"])
        out.append(t)
    return out


# ---- 热榜保鲜批（IDEAS ②轮定案）----
# 源：60s API 公共实例（开源 https://github.com/vikiboss/60s，可自部署兑底）；
# UAPIS/vvhan 本机直连不通（2026-12-07 实测弃）。
HOT_SOURCES = [
    ("微博", "https://60s.viki.moe/v2/weibo", 30),
    ("知乎", "https://60s.viki.moe/v2/zhihu", 20),
]
HOT_ID_RE = re.compile(r"^hot-(\d{8})-\d+$")
HOT_KEEP_BATCHES = 2  # 保留最近 2 批
HOT_BATCH_MAX = 5     # 每批最多 5 道


def load_existing_hot():
    """从现有 topics.json 回填热榜批——无 flag 重建不丢批。文件缺/坏返回 []。"""
    if not OUT.exists():
        return []
    try:
        rows = json.loads(OUT.read_text(encoding="utf-8"))["topics"]
    except Exception as e:
        print(f"[hot-warn] 现有 topics.json 读不出（{e}），热榜批丢弃")
        return []
    return [t for t in rows if HOT_ID_RE.match(t.get("id", ""))]


def batch_date(topic_id):
    m = HOT_ID_RE.match(topic_id)
    return m.group(1) if m else ""


def rotate_hot(hot):
    """保留最近 HOT_KEEP_BATCHES 个日期的批（id 日期即状态，无额外状态文件）。"""
    dates = sorted({batch_date(t["id"]) for t in hot}, reverse=True)
    keep = set(dates[:HOT_KEEP_BATCHES])
    dropped = [t["id"] for t in hot if batch_date(t["id"]) not in keep]
    if dropped:
        print(f"[hot] 轮换丢弃 {len(dropped)} 道：{dropped}")
    return [t for t in hot if batch_date(t["id"]) in keep]


def fetch_hot_titles():
    """抓各源热榜标题；单源失败不阻塞（用另一个源）。全失败返回 []。"""
    import requests
    titles = []
    for name, url, top_n in HOT_SOURCES:
        try:
            body = requests.get(url, timeout=15).json()
            rows = body["data"][:top_n]
            got = [r["title"].strip() for r in rows if r.get("title", "").strip()]
            titles.extend(got)
            print(f"[hot] {name}: 抓到 {len(got)} 条")
        except Exception as e:
            print(f"[hot-warn] {name} 抓取失败（{e}），跳过该源")
    return titles


def hot_prompt(titles):
    standard = (
        "你在为中文即兴口语表达训练 app 挑选时事话题。下面是今天微博和知乎热榜标题。"
        "筛选并改写成 3 分钟即兴阐述题，标准："
        "①有观点空间，能说满 3 分钟（有正反方、能举例）；"
        "②普通人的生活经验可谈，不依赖专业背景；"
        "③时事只留观点之争或已冷却话题，不追突发灾难/案件细节；"
        "④剔除娱乐八卦、灾难苦难、纯梗。"
        "改写成「你怎么看 X」或同构的一句话题，落到普通人能谈的经验层面。"
        f"输出 JSON 数组，最多 {HOT_BATCH_MAX} 题："
        '[{"title":"...","hint":"2~3 个词的切入角度"}]。'
        "没有合格题就输出 []。不要输出任何其他文字。\n热榜标题：\n"
    )
    return standard + "\n".join(f"{i}. {t}" for i, t in enumerate(titles, 1))


def build_hot_batch(key, dry_run=False):
    """抓榜 → （LLM 改写除非 dry_run）→ 新批次题列表；任一步失败返回 [] 不阻塞题库重建。"""
    titles = fetch_hot_titles()
    if not titles:
        print("[hot-warn] 全部热榜源失败，本批不出题")
        return []
    prompt = hot_prompt(titles)
    if dry_run:
        print("[dry-run] prompt 头 500 字：\n" + prompt[:500])
        return []
    if not key:
        print("[hot-skip] 未设置 SILICONFLOW_API_KEY，仅验证抓取；全量跑：SILICONFLOW_API_KEY=sk-... --hot")
        return []
    import requests
    try:
        r = requests.post(
            "https://api.siliconflow.cn/v1/chat/completions",
            headers={"Authorization": f"Bearer {key}"},
            json={"model": "deepseek-ai/DeepSeek-V4.1-Flash",
                  "messages": [{"role": "user", "content": prompt}],
                  "max_tokens": 1500, "temperature": 0.5},
            timeout=90)
        body = r.json()["choices"][0]["message"]["content"].strip()
        if body.startswith("```"):
            body = body.split("\n", 1)[1]
            if body.endswith("```"):
                body = body[:-3].strip()
        arr = json.loads(body)
        if not isinstance(arr, list):
            raise ValueError("LLM 未返回数组")
        arr = arr[:HOT_BATCH_MAX]
        today = date.today().strftime("%Y%m%d")
        primary, sub = CATEGORY_DEFAULT_TAGS["时事观点"]
        batch = [{"id": f"hot-{today}-{n:02d}",
                  "category": "时事观点",
                  "title": t["title"],
                  "timeLimitSec": 180,
                  "hint": t.get("hint", ""),
                  "primaryDim": primary,
                  "subDims": sub}
                 for n, t in enumerate(arr, 1)]
        print(f"[hot] 新批 {today}：{len(batch)} 道")
        return batch
    except Exception as e:
        print(f"[hot-fail] LLM 改写失败（{e}），本批不出题（保留已有批）")
        return []


def self_test():
    """纯逻辑自检：轮换/同日替换/去重。不碰网络、不写文件。"""
    def t(tid):
        return {"id": tid, "category": "时事观点", "title": "t", "timeLimitSec": 180,
                "hint": "", "primaryDim": "内容深度", "subDims": "结构清晰"}

    # 保留最近 2 批
    hot = [t(f"hot-2026120{i}-01") for i in (1, 2, 3)]
    kept = rotate_hot(hot)
    assert sorted(batch_date(x["id"]) for x in kept) == ["20261202", "20261203"], kept

    # 同日替换：当日旧批让位新批
    merged = [t("hot-20261207-01"), t("hot-20261207-02"), t("hot-20261206-01")]
    today = "20261207"
    merged = [x for x in merged if batch_date(x["id"]) != today] + [t("hot-20261207-03")]
    assert [x["id"] for x in merged] == ["hot-20261206-01", "hot-20261207-03"], merged

    # 轮换后旧批出局
    rotated = rotate_hot(merged)
    assert {x["id"] for x in rotated} == {"hot-20261206-01", "hot-20261207-03"}

    # 去重保首见
    assert len(dedup([t("hot-1-01"), t("hot-1-01")])) == 1
    print("[self-test] 4/4 通过")


def main():
    do_llm = "--llm-expand" in sys.argv
    do_hot = "--hot" in sys.argv
    dry = "--dry-run" in sys.argv
    if "--self-test" in sys.argv:
        self_test()
        return
    topics = build_seeds()
    # 热榜批：无 flag 重建也回填已有批（不丢）；--hot 抓新批，同日重跑替换当日批
    hot = load_existing_hot()
    if hot:
        print(f"[hot] 已有 {len(hot)} 道热榜题（批次 {sorted({batch_date(t['id']) for t in hot}, reverse=True)}）")
    if do_hot:
        today = date.today().strftime("%Y%m%d")
        hot = [t for t in hot if batch_date(t["id"]) != today]
        hot = rotate_hot(hot + build_hot_batch(os.environ.get("SILICONFLOW_API_KEY", ""), dry))
    topics = dedup(topics + hot)
    if do_llm:
        topics = llm_expand(topics)
    validate_tags(topics)
    if dry:
        print("[dry-run] 验证完毕，不写文件")
        return
    OUT.write_text(json.dumps({"topics": topics}, ensure_ascii=False, indent=1),
                   encoding="utf-8")
    # 统计
    from collections import Counter
    c = Counter(t["category"] for t in topics)
    print(f"[done] {len(topics)} 道 -> {OUT}")
    for cat in CATEGORIES:
        print(f"  {cat}: {c.get(cat, 0)}")


if __name__ == "__main__":
    main()
