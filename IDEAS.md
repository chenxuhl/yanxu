# IDEAS — 产品想法池

> 只记录，不实施。想法按时间倒序追加。

## ⑩架构评审搭车轮——深模块化三项（2026-12-15，ADR-0001 兼容）

架构评审（HTML 报告）四候选，③④②本轮带走，①（会话页状态机 22 字段/25 setState）留给会话页大功能轮（Phase 2 多轮对话）。执行：
- ③ db 打卡死链删除：markTodayDone/streak/dailyState 读写全链生产 0 调用者（连续口径唯一来源 = practice_progress），断写留表待迁移 drop；db_test 删 5 用例
- ④ 处方两 provider 改 watch dbAttemptsProvider——归一「唯一失效点」纪律（旧版直读 db 靠画像 provider 间接刷新，脆弱耦合）
- ② siliconflow 抽 chatContent 深函数：6 份 HTTP 骨架（≈150 行）归一，新 LLM 功能 = prompt+parse 两段；client 可注入立真 seam，怪返回形态可 fixture（siliconflow_test +4 用例）
- ① 未做：见 docs 架构报告（临时目录不落库，候选描述在 git 历史本条）

## ⑨讲前思路卡 + 讲后示范回答（2026-12-08 用户反馈驱动，与 ⑧ 同日落地）

**来由**：用户核心反馈——「同一话题反复练，还是不知道什么是好什么是不好；脑袋空空没思路是大多数；感觉对提升表达没帮助」。归因 = 三个缺失：无卓越范例（不知道什么是好）、无思路脚手架（脑袋空空）、无对照增量（没提升感）。

**已落**：A 评审增 modelAnswer（text 150-200 字示范 + why 对齐 focus），「如果这样讲」卡在讲后出现（讲前给全文=照念训练，红线）；B 准备单「脑袋空空？看思路」按需生成 3 个起头角度（angle/thesis/example），按题缓存 ideas_<topicId>，「不是给你背的，帮你起头」。promptVersion v3。评审 schema 增两可选键，向后兼容。

**验收（模拟器真机链路）**：思路卡真 LLM 生成三角度（远程办公题：按任务阶段分/隐性学习流失/通勤时间再分配）质量合格；静音录音全链路（录音→转写→评审→done 态范文卡+下次目标+带着目标再讲按钮全渲染）。

## ⑧Phase 1a 同题表达进化（2026-12-08 采纳 GPT 方案实施）

**来由**：docs/gpt_improve_argue.md（ChatGPT 产品升级方案）逐条压测：约六成已实现（盘点表见会话），驳回两条（密钥加密=一期自用定案、场景差异化评分=GLOSSARY 同轴定案，真实排练听众三问已是场景化实例），采纳 Phase 1a 四项。

**已落**：ReviewResult 增 focus（problem/evidence/nextGoal）与 meta（model/promptVersion=v2）；教练 prompt 五键含 focus 指令（只选一个最值得改的问题，证据逐字引原文）；previous.focus 注入「上次目标对照检查」；done 态「带着目标再讲」+ 下次目标行；ReviewCard「上次目标」行。旧数据无键不渲染，向后兼容零迁移。

**不做**：问题模式库结构化（等 focus 数据积累——正是「多次证据综合判断」的自然基础）、完整 AI 对话回合（追问已覆盖单轮，多轮=Phase 2）、数据导出（自用 YAGNI）。

**指标挂钩（GPT 第七节）**：同题改善率 / 跨题迁移率（最重要）——待真实使用数据。

## ⑦深色模式轮（2026-12-08 拍板实施，缓立项解除）

AppPalette（ThemeExtension）亮/暗双实例 + `context.palette` 纪律 + yanxuTheme(Brightness) 单构造 + ThemeMode.system（无设置项，后续有需求再加手动切换）。116 处引用机械迁移 14 文件；radar 两个 painter 走构造注入。模拟器暗色五屏验收过（首页/话题/画像暗雷达/会话准备单/跟读）。pre-commit 新增守卫：lib 页面直引 AppColors 静态实例即拒。

## ⑥架构巡检轮——六项深化全带走（2026-12-08 实施收官）

**来由**：架构巡检（Explore 代理走热点）产出 6 候选，用户拍板全部带走。**ADR-0001 例外说明**：本次是独立重构轮（不为内部质量单独开轮的规约被用户显式豁免一次）；候选与既定车的关联仍成立——Q6/热榜轮上车时已无债阻。

**已落（feat/deepen-session 5 commits，162 测试全绿）**：
1. 会话页归还录音状态给 RecordingSession（迁移债清偿；振幅采样内化 module，StopFailPolicy.keep 表达资产优先）
2. provider 失效契约进依赖链：dbAttempts/dbRecordings 唯二失效点，5 处×4 行失效簇收敛单行
3. 追问轮收进 AttemptPipeline.runFollowup（AttemptOutcome 增 transcript/attemptId）
4. 处方读题库源统一 allTopics（修 bug：用户生成题此前进不了处方；生成面试题同样排除出画像）
5. findTopic 纯函数 + topicByIdProvider + attemptPipelineProvider（4 页手写查找/装配收编）
6. buildReviewPrompt 内部按角色拆分（公开入口不变，Q6 只动 _coachPrompt）

**规约沉淀（AGENTS.md）**：派生缓存唯二失效点不得绕过；时长公式/振幅采样内化 RecordingSession。

**会话页 1210→约 1080 行**（准备单/会话态 UI 为主，录音与管线细节已过 seam）。

## ⑤真实排练轮——首页双入口「我有事要讲」（2026-12-07 拍板并当日实施）

**来由**：立项初衷是「把眼前的事讲清楚」；现有路径先问「哪项分低」再选题，用户明天要汇报时最该练的是那场汇报本身。拍板：不改题库/评分/画像架构，新增排练入口作为即兴的姊妹路径，不动首页处方（验证后再定主次）。

**已落**：`/rehearsal` 入口页（场合一句话 + 限时段）→ custom_topics 存题（category=真实排练，real- 前缀，同标题复用同题）→ 复用即兴会话页全链；评审 prompt 听众三问分支（主张明确/行动清晰两轴，同 JSON 契约）；准备单中段换「听众最想听到」三行；画像/短板聚类/处方全部排除排练（评分轴不同）；GLOSSARY 新增术语 + 处方/画像条目修订。162 测试全绿。

**不做**：排练列表页（历史走录音库）、追问禁用（真实追问演练正是排练价值）、难度分级（等数据）、对照实验（用户拍板不做）。

## ④会话屏 restyle 轮——「练前准备单」构图（2026-12-07 audit 后拍板，同日实施收官，见后续排期行）

**来由**：Hallmark audit（2026-12-07，6 屏取证）唯一 restyle 级发现——会话页 idle 态信息架构散：题卡/练前目标卡（点开看看）/计时器/录音钮各自为政，polish 只能贴底缓解（PR #6 已做），「练前准备单」构图才是根治。

**主件**：idle 态重排为一张「练前准备单」——题目+切入角度+**结构模板 chips 平铺**（退役「点开看看」收起式）+ 本次重点（画像短板，已有 weaknessHint）+ 练前目标一行，一张卡承载「练什么/怎么练/检查什么」；底部 hint 色计时器+录音钮动作区不变（PR #6 已贴底）。

**不做**：recording/done 态重排（done 评审卡架构刚立，recording 极简态成立）、新数据依赖（模板/画像/目标全部已有，无阻塞）、动画编排、真实评审效果测量（等 Q4 数据）。

**验收**：before/after 模拟器截图；analyze 0 error、测试全绿；「点开看看」交互退役后清理无引用残留。预计半天，排在 Q6（等数据）前可立即开。

## 学习科学路线图（2026-12-01 grilling 定案）

以实证学习科学（刻意练习/间隔重复/自我调节学习）为标尺评审全 app，结论：强项=即时反馈（AI 评审）+ 检索练习（即兴输出）；最大缺口=针对性（选题随机）与间隔重复。术语见 `GLOSSARY.md`。

- **Q1+Q2 已落地（2026-12-07 核账）**：六角能力模型（GLOSSARY Q22/Q23）+ 弱点画像 LLM 聚类（v0.7.0 SiliconFlowProfileGen）+ 处方按最低板块选题（prescription.dart）+ 会话页「本次重点」+ 短板注入评审 prompt，全链在 v0.11 前已收官；此行原「下一轮主线」为旧状态，避免重做
- **①轮（streak 轮）已收官（2026-12-07 实施完成）**：主件进度卡三指标已上首页（连续天数练习口径+断签宽限缺 1 天不清零/本周次数/累计开口分钟，practice_progress.dart 纯函数）；搭车六项全落——done 态卡 widget 测试、评审等待保护（busy 态 canPop+提示，saving/transcribing/reviewing 全拦）、key 说明 SelectableText、录音库点行跳该素材历史页、审计 P2 #7 底导航圆角 22→16、P2 #8 雷达标签 11→12px、vs 上次涨跌降噪选了「均分对比一行」（四行 ±1 闪烁是噪声）；**不做**照旧：done 态总分、令牌债清债、P2 #5/#9、练后自评；②开公网话题轮
- **②公网话题轮范围已定案（2026-12-07 同日拍板，源实测后收口）**：主件 = build_topics.py 热榜管线（`--hot`）。定案四点：①产物形态 A——热榜题打进 assets/topics.json 随发版更新（app 零新架构，复用现有 schema/标签/处方）；②热榜源 = 60s API（`https://60s.viki.moe/v2/weibo`、`/v2/zhihu`，开源可自部署兑底；UAPIS/vvhan 本机直连不通实测弃）；③时限沿用 timeLimitSec（时事观点 180s），不按类别区分；④每批最多 5 道，id `hot-<yyyymmdd>-<n>`，保留最近 2 批，同日重跑替换当日批；无 flag 重建不丢热榜批（从现有 topics.json 回填 hot-*）。LLM 过滤改写沿用 DeepSeek-V4.1-Flash（价值四标准照旧：观点空间/生活经验/不追突发/剔除八卦灾难纯梗），类别固定时事观点、标签沿用默认（内容深度，结构清晰）；`--dry-run` 只抓榜拼 prompt 不调 LLM（无 key 可验证）；`--self-test` 纯逻辑自检（轮换/替换/去重）。**不在本轮**：面试类专业评审体系、repo raw 拉取形态（方案 B）、app 运行时热榜
- 后续排期：②收官 → **③练前目标轮已收官（2026-12-07，PR #4 / v0.10.4 发版）**：goalBlock 喂进评审 prompt（GLOSSARY Q4-B 目标-反馈对齐），SiliconFlowReview.review / AttemptPipeline.run 透传 goal，会话页 idle 改练前目标语义；**不做**照旧：练后自评（防拖慢节奏）、目标持久化 db（YAGNI）。之后 → **④会话屏 restyle 已收官（2026-12-07 实施）**：idle 整体重排为「练前准备单」一张卡——题目+切入角度+结构模板 chips 平铺（「点开看看」收起式退役）+ 本次重点（weaknessHint 收编）+ 练前目标行；动作区（预告计时器+mic）贴底不变；追问 idle 保留原构图（追问卡置顶）；drill 徽标提为 _drillBadge 两处共用；新增准备单回归锁 2 例（chips 直选/本次重点收编），159 测试全绿；模拟器 before/after 截图未做（widget 测试锁结构，真机验收下轮搭车）。剩余 UX 遗留全部带门控：Q6 难度分级（≥10 次评审数据）、Q4-A 自评偏差曲线（待留存数据）、深色模式（缓立项产品决策）、衬线正文（audit 已判现状为正确取舍）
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

