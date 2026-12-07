# IDEAS — 产品想法池

> 只记录，不实施。想法按时间倒序追加。

## 学习科学路线图（2026-12-01 grilling 定案）

以实证学习科学（刻意练习/间隔重复/自我调节学习）为标尺评审全 app，结论：强项=即时反馈（AI 评审）+ 检索练习（即兴输出）；最大缺口=针对性（选题随机）与间隔重复。术语见 `GLOSSARY.md`。

- **下一轮主线 = Q1 能力模型正式化 + Q2 弱点画像驱动选题**：四维轴固定为数据地基 → 跨题聚合评审建议出弱点画像 → 选题按「能练弱点」排序 + 练前显示本次重点
- **①轮（streak 轮）已收官（2026-12-07 实施完成）**：主件进度卡三指标已上首页（连续天数练习口径+断签宽限缺 1 天不清零/本周次数/累计开口分钟，practice_progress.dart 纯函数）；搭车六项全落——done 态卡 widget 测试、评审等待保护（busy 态 canPop+提示，saving/transcribing/reviewing 全拦）、key 说明 SelectableText、录音库点行跳该素材历史页、审计 P2 #7 底导航圆角 22→16、P2 #8 雷达标签 11→12px、vs 上次涨跌降噪选了「均分对比一行」（四行 ±1 闪烁是噪声）；**不做**照旧：done 态总分、令牌债清债、P2 #5/#9、练后自评；②开公网话题轮
- **②公网话题轮范围已定案（2026-12-07 同日拍板，源实测后收口）**：主件 = build_topics.py 热榜管线（`--hot`）。定案四点：①产物形态 A——热榜题打进 assets/topics.json 随发版更新（app 零新架构，复用现有 schema/标签/处方）；②热榜源 = 60s API（`https://60s.viki.moe/v2/weibo`、`/v2/zhihu`，开源可自部署兑底；UAPIS/vvhan 本机直连不通实测弃）；③时限沿用 timeLimitSec（时事观点 180s），不按类别区分；④每批最多 5 道，id `hot-<yyyymmdd>-<n>`，保留最近 2 批，同日重跑替换当日批；无 flag 重建不丢热榜批（从现有 topics.json 回填 hot-*）。LLM 过滤改写沿用 DeepSeek-V4.1-Flash（价值四标准照旧：观点空间/生活经验/不追突发/剔除八卦灾难纯梗），类别固定时事观点、标签沿用默认（内容深度，结构清晰）；`--dry-run` 只抓榜拼 prompt 不调 LLM（无 key 可验证）；`--self-test` 纯逻辑自检（轮换/替换/去重）。**不在本轮**：面试类专业评审体系、repo raw 拉取形态（方案 B）、app 运行时热榜
- 后续排期：②收官 → **③练前目标轮（2026-12-07 拍板直接实施，数据依赖外唯一可开的既定项）**：主件 = 会话页结构模板选择升级为练前目标并喂进评审 prompt（GLOSSARY Q4-B 定案的实现条件：目标-反馈对齐，否则不建）——buildReviewPrompt 加 goalBlock（检查目标执行情况并在对应维度点评/建议给对齐反馈），SiliconFlowReview.review / AttemptPipeline.run 透传 goal，会话页 idle 文案改练前目标语义；**不做**：练后自评（定案刻意不配防拖慢节奏）、目标持久化 db（无历史分析消费，YAGNI）、新 schema 字段。之后 → Q6 难度分级（依赖 ≥10 次评审数据）→ Q4-A 自评偏差曲线（待留存数据）
- Q5 跟读定位「脱敏+流利度」，不做 TTS（ADR-0002）

## 公网话题即兴阐述训练（暂无名，2026-11-16）

**核心玩法**

1. app 中新增一个板块：从公网挑选**高关注度 topic**（热门话题）
2. 点进 topic → 点「开始」→ 计时 + 录音，要求在 topic 规定的**几分钟之内**完成阐述
3. 录音**转文本**后发给 **DeepSeek** 对阐述内容进行评审，输出评审结果 + 改进意见

**扩展方向**

- topic 分多个类别
- **职场面试类 topic**：引入专业 skill（专业评审体系），结合 AI 一起做评审

**实施前需要澄清的问题**

- 「几分钟」的具体时限，是否按类别区分
- DeepSeek 的接入方式（app 直连还是自建后端）、API key 放哪
- 评审维度怎么定，尤其面试类需要专业评分体系（skill 具体指什么形式）

**topic 源（2026-11-17 方向已定，方案细节待确认）**

用户约束：公网获取、价值高、适合口才锻炼。方案：热榜当原料 + LLM 过滤改写，构建期流水线（复用 tools/build_materials.py 模式）：

1. 抓取：免费热榜聚合接口（如 UAPIS，无需 key，微博/知乎等 40+ 平台）
2. LLM 过滤改写（硅基流动 DeepSeek Flash）：按「价值标准」筛选，改写成「你怎么看 X」式题目并分类
3. 产出 topics.json 打进 assets 或推 repo 供 app 拉取；app 运行时不直连热榜

价值过滤标准：①有观点空间能说 3 分钟 ②普通人有生活经验可谈 ③时事只留观点之争或已冷却话题 ④剔除娱乐八卦/灾难苦难/纯梗。

类别：时事观点（热榜保鲜）；人生哲思、职场成长（LLM 生成常青题）；面试模拟（题库 + LLM 生成：自我介绍、优缺点、情景题、压力题）。

备选：app 直连热榜 + 运行时 LLM 过滤（缺点：第三方接口不稳、烧 key）；自部署 TrendRadar 开源项目做热点监控。

**已定结论**

- **语音转文本（2026-11-17 定）**：用硅基流动 SiliconFlow 云 API，模型 `FunAudioLLM/SenseVoiceSmall`（免费模型档，同列表还有 `TeleAI/TeleSpeechASR` 备选）。接口 `POST https://api.siliconflow.cn/v1/audio/transcriptions`，multipart 传音频（≤1 小时 / ≤50MB），返回 `{"text": ...}`。
  - **PoC 已验证（2026-11-17）**：m4a 可直传（AAC-LC 64kbps，与现有跟读录音同格式，无需改 wav）；~30s 中文测试音频转写准确率约 96%（3 处同音字错），标点自动加；同一 key 调 `deepseek-ai/DeepSeek-V4.1-Flash` 评审链路跑通，四维打分 + 改进建议质量可用。LLM 会把转写错字当学员口误，正式 prompt 需注明「以下为转写稿」。
  - key 不打进 APK：app 设置页由用户自填（连 DeepSeek key 一起，或直接用硅基流动一个 key 同时调 ASR + DeepSeek），存 shared_preferences
  - 转文本抽成小接口 `transcribe(path) → text`，将来要离线/限流卡住时换 sherpa-onnx + SenseVoice 端上实现

