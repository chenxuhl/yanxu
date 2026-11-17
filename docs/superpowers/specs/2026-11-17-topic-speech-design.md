# 话题即兴阐述训练 — 设计文档

日期：2026-11-17 ｜ 状态：待批准 ｜ 范围：一期（端到端先行）

## 意图与为什么

言序目前只练「照读」：提词器跟读 + 打卡。用户要练的另一半是**即兴开口**：拿到话题、限时组织语言、讲满几分钟，并且**知道自己讲得怎么样**。新板块提供：话题 → 限时录音 → 自动转文本 → AI 评审打分 + 改进建议 → 历史回看。核心价值是「随时开口练 + 有反馈」，题材保鲜（公网热榜）是锦上添花，放二期。

## 目标 / 非目标 / 反目标

**目标**
- 四类话题（时事观点 / 人生哲思 / 职场成长 / 面试模拟）可选题、限时录音
- 录音自动转文本（免费）→ DeepSeek 维度评审 + 建议，全程 <30 秒出结果
- 尝试记录（录音 + 转写 + 评审）入库可回看；≥60 秒计入每日打卡 streak
- API key 用户自填（设置页），不打进 APK

**非目标（本期不做）**：iOS、热榜抓取流水线（二期）、端上离线 ASR、TTS 示范音频、导出分享、多用户。

**反目标（出现即失败）**
- 断网时完全不可用——录音必须永远能先存下来
- 练完要等很久才见评审——转写+评审期间必须有明确进度态
- 把用户的 API key 硬编码或打进包里

## 约束

- Android 单端（现有工程无 ios/）；Flutter 3.x + Material3 + riverpod + go_router，不引入新状态管理依赖
- 复用现有基础设施：录音（`record` 包，AAC-LC m4a 64kbps——已验证可直传硅基流动）、`shared_preferences`、drift DB（当前 schemaVersion 2）、`tools/` 内容管线模式（`build_materials.py` 为先例）
- key 明文存 shared_preferences：自用可接受，文档明确此取舍
- 种子 topics 生成脚本跑在本机/构建机（需 `SILICONFLOW_API_KEY` 环境变量），产物 JSON 提交进仓库

## 方案（考虑过的三条路）

- **A. 一期全含**（热榜流水线 + 板块全功能一起做）：依赖第三方热榜接口稳定性，交付慢 → 否
- **B. 端到端先行（选定）**：一期用 LLM 一次性生成种子 topics（≥100 道，含面试类）打包 assets，板块全功能上线天天能练；二期再接热榜做时事保鲜。理由：核心价值是练习与反馈闭环，题材保鲜是增量
- **C. 纯 LLM 生成话题、不做公网**：违背用户「公网获取高价值话题」的方向 → 否（B 的二期即补上）

## 已定决策（用户拍板）

1. 范围：方案 B（端到端先行，热榜二期）
2. ASR：硅基流动 `FunAudioLLM/SenseVoiceSmall`（免费模型档），m4a 直传已 PoC 验证
3. 评审 LLM：硅基流动托管的 DeepSeek（默认 `deepseek-ai/DeepSeek-V4.1-Flash`），与 ASR 共用一个 key
4. key 不打包：app 设置页自填，存 shared_preferences
5. 二期方向：热榜 + LLM 过滤改写的构建期流水线（已在 IDEAS.md 记录）

## 设计（以下标注「我的决定」的均为提案，可纠正）

### 1. 数据模型（我的决定）

新表 `SpeechAttempts`，schemaVersion 2 → 3，迁移仅 `createTable`（v2 迁移模式照抄）：

```dart
class SpeechAttempts extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get topicId => text()();
  TextColumn get filePath => text()();      // 存文件名（v2 起的惯例），播放时按文档目录拼回
  DateTimeColumn get createdAt => dateTime()();
  IntColumn get durationSec => integer()();
  TextColumn get transcript => text().nullable()();  // 转写成功后回填
  TextColumn get review => text().nullable()();      // 评审 JSON（见下）成功后回填
}
```

不设 status 字段：以 transcript/review 是否为 null 推断进度，历史页据此显示「补转写/补评审」按钮。打卡复用：`durationSec ≥ 60` 的 attempt 触发现有 `_markTodayDone` 同款逻辑（抽成公共方法 `markTodayDone()`）。

### 2. 种子 topics（我的决定）

`assets/topics.json`，格式：

```json
{
  "topics": [
    {"id": "cur-001", "category": "时事观点", "title": "你怎么看远程办公会成为主流吗？",
     "timeLimitSec": 180, "hint": "可从效率、协作、边界感三个角度切入"}
  ]
}
```

- **题库来源 = 经典话题收集 + LLM 生成补充**（用户定）：经典辩论辩题（如「人性本善/本恶」）、经典演讲题、经典面试题先收集，再按四类用 LLM 补足数量
- 四类各 ≥25 道（总 ≥100）：时事观点、人生哲思、职场成长、面试模拟（自我介绍、优缺点、情景题、压力题四小类）
- `timeLimitSec` 默认：时事/哲思/职场 180s，面试模拟 120s
- 生成方式：新脚本 `tools/build_topics.py`（模型 `deepseek-ai/DeepSeek-V4.1-Flash`，key 用本机 `~/.siliconflow_api_key`，纯 Python 无需 Flutter 环境）；**检查点：生成的题目列表先交用户过目一轮，再提交进仓库**
- 今日推荐复用 `dailyPick` 模式（day % topics.length），保证同一天稳定

### 3. 页面与路由（我的决定）

| 路由 | 页面 | 要点 |
|---|---|---|
| `/topics` | TopicsPage | 分类 chips 过滤 + 题目列表（题面、时限、已练次数）；今日推荐置顶卡 |
| `/topic-session/:id` | TopicSessionPage | 题面 + hint + **构思提示卡**（切入角度 hint + 可点选结构模板：PREP 观点→理由→例子→重申 / 正反合 / 时间轴 / 面试题自动选 STAR；录音中缩为一行小字）+ 倒计时 + 大录音钮（复用 reader 的按钮样式与暂停/继续逻辑）；停止或倒计时归零自动停 |
| `/topic-history/:topicId` | AttemptHistoryPage | 该题尝试列表：播放（复用 history_page 的播放模式）+ 转写文本 + 评审卡；transcript 空显示「补转写」 |
| `/settings` | SettingsPage | 硅基流动 key 输入（obscured）+ 保存；首页与 topics 页 AppBar 齿轮入口 |

**录音结束分支**：时长 <30s → 不保存，SnackBar 提示；≥30s → 立即存 attempt（transcript/review 为 null，网络失败也不丢录音）→ 页面进入「转写中…」→ 回填 transcript →「评审中…」→ 回填 review → 展示评审卡。倒计时归零视为正常完成。

**首页**：新增「即兴挑战」入口卡（今日推荐话题 + 开始按钮），置于今日跟读推荐之下。

### 4. 服务层（我的决定）

```
lib/services/siliconflow.dart
  abstract class TranscriptService { Future<String> transcribe(String path); }
  abstract class ReviewService { Future<ReviewResult> review({required topic, required transcript}); }
  class SiliconFlowTranscript implements TranscriptService   // multipart POST /v1/audio/transcriptions
  class SiliconFlowReview implements ReviewService           // POST /v1/chat/completions
  class ReviewResult { scores, comments, suggestions }       // 从评审 JSON 解析
```

- 抽象接口是为二期换端上 ASR（sherpa-onnx）留的缝（IDEAS.md 承诺）
- **模型名写死为常量**（集中定义一处）：设置页只填 key，不暴露模型选择；将来硅基流动换/下架模型时改常量发版即可（自用发版成本≈0）
- 新依赖仅 `http`（纯 Dart 包）
- 无 key 时引导跳设置页；请求超时、429 限流给明确 SnackBar
- **必做：主 `AndroidManifest.xml` 加 `android.permission.INTERNET`**——现有主 manifest 无此权限（debug/profile 例外），本功能是 app 首次联网，漏加则 release 包全部请求失败

### 5. 评审 prompt（我的决定）

- **通用类**（时事/哲思/职场）：表达教练视角，四维各 1-10 分 + 一句话点评——内容深度、结构清晰、语言表达、说服力；末尾 2-3 条最值得做的改进建议
- **面试类**：面试官视角，四维——切题度、结构化表达（STAR）、逻辑严谨、自信流畅；建议按「下一场面试怎么改」口吻
- 两套 prompt 均注明：**输入为语音转写稿，可能含同音字转写误差**（PoC 发现 LLM 会把转写错字当学员口误，需隔离）
- 要求**严格 JSON 输出**（scores/comments/suggestions 三段），便于解析入库与渲染；输出 ≤250 字

### 6. 错误与离线（我的决定）

录音永不因网络失败丢失（先存库后转写）；转写/评审失败在会话页给「重试」，也可去历史页补；补转写成功后自动接续评审。

## 留给实现者

评审卡与列表的具体 UI 布局、进度态文案、http 超时与重试参数、种子题目的人工抽检标准、TopicsPage 列表排序细节。

## 二期（记录，不实施）

热榜抓取 + LLM 过滤改写流水线（`tools/fetch_topics.py` + 定时任务）、topics 远端分发、端上离线 ASR（sherpa-onnx + SenseVoice int8）。
