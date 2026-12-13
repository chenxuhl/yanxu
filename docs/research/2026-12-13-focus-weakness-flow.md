# 焦点→短板链路现状：nextGoal 的数据流到底接到哪

日期：2026-12-13 · 类型：research（wayfinder 票 #20，地图 #19）
方法：全部结论回溯到本仓库源码（文件:行），静态阅读，未运行 app（本机无 SDK）。运行时才能确认的行为单独列在「未验证的假设」。

术语依 `GLOSSARY.md`：短板（跨题目反复出现的毛病，LLM 聚类，挂在板块下）、处方（按画像给「今天练什么」）、同题表达进化（focus = problem/evidence/nextGoal）、练前目标（录音前自选的结构模板）。

---

## 一、数据流图（文字版）

```
【评审产出】ReviewResult
  scores / comments / suggestions / highlights / focus{problem,evidence,nextGoal} / meta / modelAnswer
  （lib/services/review_result.dart:55-86；focus 三键解析 226-240，缺一即 null 宁缺不残）
        │
        ▼ 边1：落库【通】
【SpeechAttempts.review 列】encodeReview 全字段 JSON 序列化（含 focus）
  attempt_pipeline.dart:32-56（focus 序列化 39-44）
  写入点：db.updateAttemptReview(attempt.id, encodeReview(review))，attempt_pipeline.dart:119
  无独立表、无 SharedPreferences——nextGoal 唯一持久化位置就是这团 JSON
        │
        ├──────────────▶ 边2：落库 → 短板聚类【部分通：只有 suggestions 一个字段通】
        │   collectSuggestions 只取 parseReview(raw).suggestions
        │   weakness_profile.dart:17-33（real- 排练题排除 27；封顶 40 条、新→旧 21-32）
        │   → SiliconFlowProfileGen.generate({suggestions})：prompt 只吃建议列表
        │   siliconflow.dart:414-460（接口 418：唯一参数 List<String> suggestions；prompt 正文 434-437）
        │   focus.problem/evidence/nextGoal、comments、highlights 全部不进聚类
        │   产物缓存 SharedPreferences 'weakness_profile_v1'，按已评审数戳
        │   providers.dart:251-274
        │
        ├──────────────▶ 边3：聚类 → 处方【不通】
        │   prescribe() 输入只有 AbilityProfile（各角均分）+ 题库/素材/排除集，无任何弱点参数
        │   prescription.dart:78-190（选角=打分四角均分最低优先 107-116；
        │   forceDim 只是板块名 119-122；练前重点=固定文案表 kDimFocus 44-53，
        │   注释自认「后续可按短板个性化」43）
        │   注意：画像的另一条流（评审 scores → abilityProfileProvider 板块均分 → 处方选角）
        │   是通的，providers.dart:184-193——但那是分数流，不是短板文字流
        │
        ├──────────────▶ 边4：聚类 → 评审 prompt【通（跨题）】
        │   weaknessProfileProvider → 会话页 run(weakness:) → _coachPrompt weaknessBlock
        │   topic_session_page.dart:308-309；siliconflow.dart:132-137
        │   注入的是全部短板文字（顿号连接）；idle 准备单「本次重点」只显示第一条
        │   topic_session_page.dart:893
        │
        └──────────────▶ 边5/6：落库 → 下次评审 prompt（previous）【仅同题】
            _previousReview：db.attemptsOf(attempt.topicId)（id 倒序），
            跳过 id≥当前与 review==null/坏 JSON 的行，取第一个可解析评审
            attempt_pipeline.dart:107、128-140；db.dart:272-277
            边5【通】：同题 → prevBlock 注入上次分数+建议，siliconflow.dart:124-130
            边6【通，仅同题】：previous.focus != null → 注入
              「上次给定的训练目标：nextGoal（针对问题：problem）——本次重点检查是否做到」
              siliconflow.dart:131
            边6b【不通】：跨题（不同 topicId）永不注入——attemptsOf 只按 topicId 查
            边6c【断·串扰】：追问轮评审以同 topicId 落库且可被 parseReview 解析
              （单角 JSON，siliconflow.dart:540；落库 attempt_pipeline.dart:171-173）
              → 下次同题常规评审的 previous 被「最新的可解析评审」顶替成追问单角评审，
              previous.focus 消失——追问截断同题 focus 对照链（静态推断，见未验证假设）
            边7【通，但无 focus】：真实排练走同一 run() 管线、同一 topicId 查 previous
              （buildReviewPrompt 按 category 分发，siliconflow.dart:91-97）
              排练分支注入【上次排练同一场合】分数+建议 siliconflow.dart:173-179；
              但排练 prompt 输出四键无 focus（siliconflow.dart:202）→ 排练评审永远无 nextGoal
```

补充边（人在环）：

- 用户选结构模板 → goal → goalBlock 注入（topic_session_page.dart:311-313；siliconflow.dart:145-151）——练前目标链路【通】，与短板/focus 无关。
- done 态「下次目标」行读当前评审的 `_review!.focus!.nextGoal`（topic_session_page.dart:1174）——展示的就是已落库的那份（评审先写库再返回 UI，attempt_pipeline.dart:119）。ReviewCard「上次目标」行读 `previous!.focus!.nextGoal`（review_card.dart:86-100）。

## 二、五问逐答

### 问1：短板聚类的 prompt 吃哪些字段？

**只吃历次 `suggestions`，完全不吃 focus.problem/evidence/nextGoal。**

- 收集：`collectSuggestions`（weakness_profile.dart:17-33）遍历全部 attempts，`parseReview(raw).suggestions` 逐条取出；排除 `real-` 前缀的排练题（:27）；按 id 降序封顶 40 条。
- 聚类：`SiliconFlowProfileGen.generate({required List<String> suggestions})`（siliconflow.dart:418）——接口唯一参数就是建议字符串列表，prompt 正文（:434-437）把它们逐行 `- ` 拼进「历次改进建议（共 N 条）」，让 LLM 归纳 2~3 条共性短板，输出 `{"weaknesses":[…]}`。
- 分数、点评、highlights、focus 三键都不进聚类。评审 JSON 里存了 focus，但收集层只解 suggestions 一个键（weakness_profile.dart:26）。

### 问2：处方选题读不读短板？

**不读。板块和文字都不读——处方与短板之间没有任何数据边。**

- `prescribe`（prescription.dart:78-190）的输入：`AbilityProfile`（六角各角均分与样本数）、题库、素材、到期集、排除集、forceDim、skip。没有弱点参数。
- 选角规则 = 打分四角均分最低优先（prescription.dart:107-116），数据源是 `abilityProfileProvider` 聚合的评审分数（providers.dart:184-193）——这是「分数流」，不是「短板流」。
- 练前重点 `Prescription.focus` 来自固定文案表 `kDimFocus`（prescription.dart:44-53），注释自认「v0.11 固定文案；后续可按短板个性化」（:43）——挂钩点已预留但未接。
- 画像页短板卡 `_weakCard`（profile_page.dart:324-369）是纯展示卡，没有按钮；「练这个」按钮在**板块行** `_dimRow`（profile_page.dart:313-317），`_train` 调 `prescribe(forceDim: dim)` 传的是雷达行自己的板块名（profile_page.dart:239-252），不是从短板文字反推的板块。
- 结构性缺口：GLOSSARY 说短板「挂在具体板块下」，但实现里 `weaknessProfileProvider` 是 `List<String>`（providers.dart:251）——聚类输出就没有板块归属，想接也没得接。

### 问3：评审 prompt 的「本次重点」weaknessHint 来自哪？

**来自短板文字（LLM 聚类产物），不是练前目标，更不是 focus.nextGoal。**

- 代码里没有 `weaknessHint` 这个标识符（全仓 rg 无命中；那是 IDEAS ④ 的速记）。实际链路：`weaknessProfileProvider` → `run(weakness: …)`（topic_session_page.dart:308-309）→ `_coachPrompt` 的 weaknessBlock（siliconflow.dart:132-137），注入**全部**短板文字；idle 准备单「本次重点：${weaknesses.first}」只显示**第一条**（topic_session_page.dart:893）。
- 三者在 prompt 里是三个互相独立的 block：
  - `prevBlock`（siliconflow.dart:124-131）＝同题链：上次分数+建议＋（若有）focus.nextGoal 对照指令；
  - `weaknessBlock`（:132-137）＝跨题聚类短板；
  - `goalBlock`（:145-151）＝练前目标（用户本次选的结构模板）。
- 所以「本次重点」= 跨题的短板聚类文字；focus.nextGoal 只在**同题**时经 prevBlock 进来；练前目标是用户本次自选的模板。三者语义有重叠（都是「这次注意什么」），但目前互不知晓。

### 问4：nextGoal 落在哪？下次评审什么时候注入？

**落在 ReviewResult JSON 内（SpeechAttempts.review 文本列），无独立表；仅在同题下次评审时经 previous.focus 注入。**

- 持久化：`encodeReview`（attempt_pipeline.dart:32-56）在 focus 非空时序列化 `problem/evidence/nextGoal` 三键（:39-44），随 `db.updateAttemptReview(attempt.id, …)`（:119）写入 `SpeechAttempts.review` 列（db.dart:48）。全仓 `nextGoal` 的落点只有这团 JSON（rg 全量核对：review_result.dart / siliconflow.dart / attempt_pipeline.dart / topic_session_page.dart 四处，无第二存储）。
- 注入条件：`_previousReview`（attempt_pipeline.dart:128-140）按 `db.attemptsOf(attempt.topicId)` 查——**同 topicId 且 id 更早且 review 可解析**。找到后 `previous.focus != null` 才注入（siliconflow.dart:131）。任意题（不同 topicId）不注入。
- 展示闭环：done 态「下次目标」行（topic_session_page.dart:1174）→「带着目标再讲」重置状态同题重录（:1193-1210）→ 新 attempt id 更大 → previous 命中上一轮 → nextGoal 注入。**同题内闭环是通的**。

### 问5：同题判定的查找键？重复讲/追问/真实排练走不走同一条 previous 逻辑？

**查找键 = topicId（＋ attempt id 时序）。三种题型各不相同：**

- **重复讲 4/3/2**：走同一条。每轮录音都 `addAttempt`（topic_session_page.dart:259），前两轮不评审（review == null，被 `_previousReview` 的 :123 跳过），末轮 `run()` 的 previous 查找照常命中同题历史评审。若同题此前练过，重复讲的末轮也会带 previous（含 focus）。
- **追问**：**不走**。`runFollowup`（attempt_pipeline.dart:145-176）自建管线，不调 `_previousReview`，不注入 previous/weaknesses/goal。且追问评审以**同 topicId** 落库（:171-173），其单角 JSON 可被 `parseReview` 解析（siliconflow.dart:540）——于是它成了同题「最新的可解析评审」，会把下一次同题常规评审的 previous 顶替掉：prevBlock 里出现的是追问的应变力单角分数，`previous.focus` 为 null，**focus 对照链被截断**（静态推断，见未验证假设）。
- **真实排练**：走同一 run() 管线与同一 topicId 查找（buildReviewPrompt 按 `category == kRehearsalCategory` 分发到 `_rehearsalPrompt`，siliconflow.dart:91-97）。同标题复用同题（rehearsal_page.dart:44-61，`real-` 前缀 id），所以同场合再练能带上次排练的分数+建议（siliconflow.dart:173-179）——但排练 prompt 输出四键无 focus（:202），排练评审永远没有 nextGoal；排练建议/分数也被聚类与画像排除（weakness_profile.dart:27；providers.dart:188-189）。

## 三、断边清单（票 #21 跨题连续性的选项空间）

| # | 断边 | 现状证据 | 若要接上，最小改动在哪 |
|---|------|----------|------------------------|
| 1 | focus（problem/evidence/nextGoal）→ 短板聚类 | 聚类只吃 suggestions（weakness_profile.dart:26；siliconflow.dart:418） | `collectSuggestions` 同时收集 focus.problem/nextGoal，在 gen prompt 里以「用户上次被点名的目标」身份与建议并列（数据已在库，只动收集函数与 prompt 拼装） |
| 2 | 短板文字 → 处方练前重点 | `Prescription.focus` = kDimFocus 固定文案（prescription.dart:44-53，:43 注释已预留） | prescribe 增可选 `weaknessText` 参数，非空时替换 kDimFocus 文案——一处字符串来源切换 |
| 3 | 短板文字 → 处方选题（避开/针对） | prescribe 无弱点参数（prescription.dart:78-100） | 先补结构：短板 `List<String>` 无板块归属（providers.dart:251），聚类 prompt 改输出 `{dim, text}` 并结构化存储，处方才能按板块避题 |
| 4 | focus.nextGoal 跨题注入下次评审 | `_previousReview` 只查同 topicId（attempt_pipeline.dart:130） | `run()` 增一条跨题 fallback：从 dbAttempts 取最近一次带 focus 的评审，作为新 block 注入 `_coachPrompt`（注意与 weaknessBlock 的语义重叠，需要产品定夺谁说话） |
| 5 | 追问顶替同题 previous（串扰） | 追问评审可解析、同 topicId、id 更新（attempt_pipeline.dart:171-173；siliconflow.dart:540） | `_previousReview` 跳过单角追问评审（判据：scores 只含「应变力」一键），或在追问 review JSON 里加类型标记 |
| 6 | 短板板块归属缺失（结构缺口） | GLOSSARY 说「挂在具体板块下」，实现是纯字符串列表（providers.dart:251） | 聚类输出结构化 `{dim, text}`，缓存格式升 v2——是断边 2/3 的前置 |

跨题现状一句话：**评审→落库通、suggestions→聚类→评审 prompt 通（跨题）；focus 三键只在同题内闭环，出题即断；短板文字对处方零输出；追问还会咬断同题 focus 链。**

## 四、未验证的假设

以下为静态代码推断，依赖运行时才能确认，未混入上文结论：

1. **追问顶替 previous（断边 5）**：推演依据是 attemptsOf 按 id 倒序取第一个可解析评审（db.dart:272-277；attempt_pipeline.dart:128-140）＋ 追问评审 JSON 可被 parseReview 解析（scores/comments/suggestions 三键齐全）。未实际跑一条「同题追问后再常规评审」的链路验证 prevBlock 实际内容。
2. **SiliconFlowProfileGen 输出质量**：实际返回是否稳定 ≤20 字、是否真的归纳出「跨题模式」——LLM 行为，静态不可验证。
3. **weaknessProfileProvider 缓存戳行为**：评审数变化时的实际刷新（SharedPreferences 运行时状态）依赖真机。
4. **极端空库时排练题可能进 coldStart 回落池**：处方 taggedPool 靠 `primaryDim != null` 天然排除排练题（排练存 custom_topics 不传 primaryDim，rehearsal_page.dart:53-58），但 coldStart 的 fallback 池（prescription.dart:158-161）只排除面试与 excludeIds——空标签库的极端情况下理论上可回落到排练题。正常题库下不可达，未验证。
5. **「带着目标再讲」闭环**：代码路径完整（topic_session_page.dart:1193-1210 → 新 attempt → previous 命中），但依赖 `db.addAttempt` 的 autoIncrement 严格递增（跨设备恢复等场景未考察）。
