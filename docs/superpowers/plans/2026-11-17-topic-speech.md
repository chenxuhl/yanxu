# 话题即兴阐述训练（一期）实施计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 言序 app 新增「即兴挑战」板块：选话题 → 限时录音 → 硅基流动转文本 → DeepSeek 四维评审 → 历史回看，种子题库 ≥100 道（经典 + LLM 生成）。

**Architecture:** 数据层 drift v3（新 `speech_attempts` 表）+ 纯 Dart 服务层（`lib/services/siliconflow.dart`，转写/评审抽象接口 + 硅基流动实现）+ 四个新页面挂 go_router，复用现有录音/打卡/shared_preferences 基础设施。种子题库走 `tools/build_topics.py` 构建期生成。

**Tech Stack:** Flutter (Android-only) / drift 2.35 / riverpod / go_router / record / just_audio / 新增 `http` / Python3（题库生成脚本）

**Spec:** `docs/superpowers/specs/2026-11-17-topic-speech-design.md`（本计划从 spec 出发，两者一起读）

## Global Constraints

- Android 单端；不引入新状态管理依赖（沿用 riverpod）；新增 Dart 依赖仅 `http: ^1.2.0`
- 模型名写死常量，集中一处：`kSiliconFlowTranscribeModel = 'FunAudioLLM/SenseVoiceSmall'`、`kSiliconFlowReviewModel = 'deepseek-ai/DeepSeek-V4.1-Flash'`；设置页只填 key
- key 只从 `SharedPreferences`（键名 `siliconflow_api_key`）读取，禁止硬编码/打包
- 门槛常量：尝试 `<30s` 不保存；`≥60s` 计打卡（跟读 `≥10s` 打卡门槛不动）
- DB `schemaVersion 2→3`，迁移仅 `createTable(speechAttempts)`；录音 `filePath` 只存文件名
- 主 `AndroidManifest.xml` 必须加 `<uses-permission android:name="android.permission.INTERNET"/>`
- 评审 prompt 必须注明输入为转写稿（同音字误差隔离）；要求严格 JSON 输出，解析需容忍 ```json 围栏
- UI 文案中文；提交信息中文 `feat:`/`test:` 风格，结尾 `Co-Authored-By: Claude Code <noreply@anthropic.com>`
- **本机无 Flutter SDK**：数据层与纯 Dart 测试用 Dart harness 跑（见 Task 1 Step 0）；`flutter analyze` / `flutter test` / 真机验证只能在构建机做，UI 任务的验证步骤标注「构建机」
- Dart SDK（本机）：`~/tools/dart-sdk-dl/dart-sdk/bin/dart`

## Review Focus

1. **转写同音字误差被 LLM 当口误** → prompt 必须注明「以下为语音转写稿」。测试：Task 3 断言 prompt 含「转写」
2. **LLM 输出带 ```json 围栏** → 解析必须剥围栏。测试：Task 3 `parseReview 容忍围栏`
3. **倒计时归零时录音进行中** → 必须自动停止并走保存分支，不丢弃。验证：Task 5 构建机手动清单
4. **无 key / 401** → 不崩溃，引导设置页或明确报错。测试：Task 3 异常映射；Task 5 手动清单
5. **断网时已录音内容丢失** → attempt 必须先入库后转写。测试：Task 1 `addAttempt` 独立入库；Task 5 手动清单

---

### Task 1: DB v3 — SpeechAttempts 表 + 迁移 + 数据方法

**Files:**
- Modify: `lib/data/db.dart`
- Modify: `lib/data/db.g.dart`（harness codegen 产物，拷回）
- Test: `test/db_test.dart`（追加）

**Interfaces:**
- Consumes: 现有 `AppDb`、`MigrationStrategy` 模式（db.dart:41）、`_markTodayDone`（db.dart:46）
- Produces: `Future<void> addAttempt(String topicId, String filePath, int durationSec)`（≥60s 时自动打卡）；`Future<void> updateAttemptTranscript(int id, String transcript)`；`Future<void> updateAttemptReview(int id, String reviewJson)`；`Future<List<SpeechAttempt>> attemptsOf(String topicId)`（id 倒序）；`Future<Map<String, int>> attemptCounts()`；生成类 `SpeechAttempt{id:int, topicId:String, filePath:String, createdAt:DateTime, durationSec:int, transcript:String?, review:String?}`

- [ ] **Step 0: 准备 Dart harness（一次性，已存在则跳过）**

```bash
mkdir -p /tmp/yanxu-codegen/lib/data /tmp/yanxu-codegen/test
cat > /tmp/yanxu-codegen/pubspec.yaml <<'EOF'
name: yanxu_codegen
publish_to: "none"
environment:
  sdk: ^3.12.0
dependencies:
  drift: 2.35.4
  path: ^1.9.1
  http: ^1.2.0
dev_dependencies:
  drift_dev: 2.35.3
  build_runner: 2.17.1
  sqlite3: ^3.9.1
  test: ^1.25.0
EOF
# db.dart 拷入并 stub 掉 path_provider：
sed "s|import 'package:path_provider/path_provider.dart';||" lib/data/db.dart > /tmp/yanxu-codegen/lib/data/db.dart
python3 - <<'PY'
import re
p = '/tmp/yanxu-codegen/lib/data/db.dart'
s = open(p).read()
s = re.sub(r"LazyDatabase _open\(\) \{.*?\n\}\n",
  "LazyDatabase _open() =>\n    LazyDatabase(() => throw UnsupportedError('codegen harness only'));\n", s, flags=re.S)
open(p, 'w').write(s)
PY
cd /tmp/yanxu-codegen && ~/tools/dart-sdk-dl/dart-sdk/bin/dart pub get
```

每次改动 `lib/data/db.dart` 后同步 harness：重复上面 `sed` + python stub 两步 → `dart run build_runner build` → `cp /tmp/yanxu-codegen/lib/data/db.g.dart lib/data/db.g.dart` → 测试同步：`sed -e 's|package:yanxu/|package:yanxu_codegen/|g' -e 's|package:flutter_test/flutter_test.dart|package:test/test.dart|' test/db_test.dart > /tmp/yanxu-codegen/test/db_test.dart`

- [ ] **Step 1: 写失败测试**（追加到 `test/db_test.dart`；v2 旧库用原生 sqlite3 造，参照文件里已有的 v1 迁移测试模式）

```dart
test('v2 旧库升级到 v3：历史数据保留，speech_attempts 可用', () async {
  final dir = Directory.systemTemp.createTempSync();
  final dbFile = File('${dir.path}/m23.db');
  final raw = sqlite3.open(dbFile.path);
  // 建 recordings / daily_state / material_stats 三张 v2 表（结构同 v1 迁移测试 + 点击统计表）
  raw.execute('CREATE TABLE recordings (id INTEGER PRIMARY KEY AUTOINCREMENT, '
      'material_id TEXT NOT NULL, file_path TEXT NOT NULL, '
      'created_at INTEGER NOT NULL, duration_sec INTEGER NOT NULL)');
  raw.execute('CREATE TABLE daily_state (day INTEGER NOT NULL PRIMARY KEY, '
      'done INTEGER NOT NULL DEFAULT 0)');
  raw.execute('CREATE TABLE material_stats (material_id TEXT NOT NULL PRIMARY KEY, '
      'open_count INTEGER NOT NULL DEFAULT 0, last_opened_at INTEGER NOT NULL)');
  raw.execute("INSERT INTO recordings (material_id, file_path, created_at, duration_sec) "
      "VALUES ('m1', 'rec.m4a', 0, 30)");
  raw.execute('PRAGMA user_version = 2');
  raw.close();

  final v3 = AppDb(NativeDatabase(dbFile));
  expect((await v3.recordingsOf('m1')).length, 1, reason: '录音记录必须保留');
  await v3.addAttempt('cur-001', 'a.m4a', 90);
  expect((await v3.attemptsOf('cur-001')).length, 1, reason: '新表可用');
  await v3.close();
  dir.deleteSync(recursive: true);
});

test('即兴尝试 ≥60 秒计入打卡，<60 秒不计', () async {
  await db.addAttempt('cur-001', 'a.m4a', 30);
  expect(await db.streak(), 0);
  await db.addAttempt('cur-001', 'b.m4a', 90);
  expect(await db.streak(), 1);
});

test('尝试回填转写与评审，attemptsOf 按 id 倒序', () async {
  await db.addAttempt('cur-001', 'a.m4a', 120);
  await Future.delayed(const Duration(milliseconds: 50));
  await db.addAttempt('cur-001', 'b.m4a', 120);
  final rows = await db.attemptsOf('cur-001');
  expect(rows.first.filePath, 'b.m4a');
  await db.updateAttemptTranscript(rows.first.id, '大家好');
  await db.updateAttemptReview(rows.first.id, '{"scores":{}}');
  final after = (await db.attemptsOf('cur-001')).first;
  expect(after.transcript, '大家好');
  expect(after.review, '{"scores":{}}');
});

test('attemptCounts 按题聚合次数', () async {
  await db.addAttempt('cur-001', 'a.m4a', 90);
  await db.addAttempt('cur-002', 'b.m4a', 90);
  await db.addAttempt('cur-002', 'c.m4a', 90);
  final counts = await db.attemptCounts();
  expect(counts['cur-001'], 1);
  expect(counts['cur-002'], 2);
});
```

- [ ] **Step 2: 同步 harness，跑测试确认失败**（编译错：`addAttempt` 未定义）
  Run: `cd /tmp/yanxu-codegen && ~/tools/dart-sdk-dl/dart-sdk/bin/dart test test/db_test.dart`

- [ ] **Step 3: 实现**（`lib/data/db.dart`）
  - `SpeechAttempts` 表类（列同 Interfaces 的 `SpeechAttempt` 字段，`filePath` 惯例同 `Recordings`）
  - `@DriftDatabase(tables: [..., SpeechAttempts])`；`schemaVersion => 3`；`onUpgrade` 里 `if (from < 3) await m.createTable(speechAttempts);`（保留现有 `from < 2` 分支）
  - `addAttempt`：insert 后 `if (durationSec >= 60) await markTodayDone();`——把现有 `_markTodayDone` 改名为公共 `markTodayDone()`，`addRecording` 与 `addAttempt` 共用
  - `updateAttemptTranscript` / `updateAttemptReview`：`(update(speechAttempts)..where((s) => s.id.equals(id))).write(...)`
  - `attemptsOf`：where topicId + `OrderingTerm.desc(id)`；`attemptCounts`：`select(speechAttempts).get()` 后 Dart 侧聚合
- [ ] **Step 4: harness codegen + 全量测试通过**
  同步 harness（Step 0 尾注命令）→ `dart run build_runner build` → `cp` db.g.dart 回仓库 → `dart test`，Expected: 全部 PASS（含原有 13 条）
- [ ] **Step 5: Commit**

```bash
git add lib/data/db.dart lib/data/db.g.dart test/db_test.dart
git commit -m "feat: speech_attempts 表 + v2→v3 迁移，即兴尝试入库/打卡

Co-Authored-By: Claude Code <noreply@anthropic.com>"
```

### Task 2: Topic 模型 + 解析 + provider

**Files:**
- Create: `lib/data/topics.dart`（纯 Dart，无 flutter import，harness 可测）
- Modify: `lib/data/providers.dart`（加 `topicsProvider`，用 `rootBundle`）
- Create: `assets/topics.json`（3 道样例占位，schema 见下；真实题库 Task 8 替换）
- Modify: `pubspec.yaml`（flutter.assets 加 `- assets/topics.json`；dependencies 加 `http: ^1.2.0`）
- Test: `test/topics_test.dart`

**Interfaces:**
- Produces: `class Topic { final String id; final String category; final String title; final int timeLimitSec; final String? hint; }`；`List<Topic> parseTopics(String raw)`（topics.json 全文 → 列表，schema 不符抛 FormatException）；`Topic dailyTopicPick(List<Topic> all, DateTime now)`（`day % all.length`，同日稳定，模式同 materials.dart:42）；`final topicsProvider = FutureProvider<List<Topic>>…`（读 `assets/topics.json`）

- [ ] **Step 1: 写失败测试**（`test/topics_test.dart`）

```dart
const sample = '{"topics":[{"id":"cur-001","category":"时事观点","title":"你怎么看远程办公？",'
    '"timeLimitSec":180,"hint":"效率、协作"},{"id":"int-001","category":"面试模拟",'
    '"title":"请做一个自我介绍","timeLimitSec":120}]}';

void main() {
  test('parseTopics 解析全部字段', () {
    final ts = parseTopics(sample);
    expect(ts.length, 2);
    expect(ts.first.id, 'cur-001');
    expect(ts.first.timeLimitSec, 180);
    expect(ts.first.hint, '效率、协作');
    expect(ts.last.hint, isNull);
  });
  test('parseTopics 空 topics 抛 FormatException（防加载到坏文件）', () {
    expect(() => parseTopics('{"topics":[]}'), throwsFormatException);
  });
  test('dailyTopicPick 同日稳定且在范围内', () {
    final all = parseTopics(sample);
    final d = DateTime(2026, 11, 17);
    expect(identical(dailyTopicPick(all, d), dailyTopicPick(all, d)) ||
        dailyTopicPick(all, d).id == dailyTopicPick(all, d).id, isTrue);
  });
}
```

- [ ] **Step 2: harness 跑测试确认失败**（harness 直接放 `lib/data/topics.dart` 真文件——它无 flutter 依赖；`sed -e 's|package:flutter_test/flutter_test.dart|package:test/test.dart|' -e 's|package:yanxu/data/topics.dart|package:yanxu_codegen/data/topics.dart|' test/topics_test.dart > /tmp/yanxu-codegen/test/topics_test.dart`）
- [ ] **Step 3: 实现** `lib/data/topics.dart`（`jsonDecode` → 校验 `topics` 列表非空 → 逐项取字段；`dailyTopicPick` 照抄 `dailyPick` 模式）；`providers.dart` 加 `topicsProvider`（`rootBundle.loadString('assets/topics.json')` → `parseTopics`）；建占位 `assets/topics.json`（上面 sample 的 3 道扩充版，含四类各 1 道）；pubspec 两处改动
- [ ] **Step 4: harness 测试通过**；`pubspec.yaml`/assets 的最终验证归入 Task 8 构建机检查
- [ ] **Step 5: Commit** `git commit -m "feat: Topic 模型与 topics.json 加载（占位题库）…"`

### Task 3: 硅基流动服务层（转写 + 评审）

**Files:**
- Create: `lib/services/siliconflow.dart`
- Modify: `android/app/src/main/AndroidManifest.xml`（INTERNET 权限，加在 `<manifest>` 下、`<application>` 外）
- Test: `test/siliconflow_test.dart`

**Interfaces:**
- Consumes: 无（不 import topics.dart，参数用原始类型——保 harness 纯净）
- Produces:
  - 常量 `kSiliconFlowTranscribeModel`、`kSiliconFlowReviewModel`（值见 Global Constraints）、端点 `https://api.siliconflow.cn/v1/audio/transcriptions`、`https://api.siliconflow.cn/v1/chat/completions`
  - `ReviewResult{scores: Map<String,int>, comments: Map<String,String>, suggestions: List<String>}`
  - `ReviewResult parseReview(String body)` — 剥 ```json 围栏 → jsonDecode → 缺键抛 FormatException
  - `String buildReviewPrompt({required String title, required String category, required String transcript})` — category == '面试模拟' 用面试官视角（切题度/结构化表达 STAR/逻辑严谨/自信流畅），否则表达教练（内容深度/结构清晰/语言表达/说服力）；均含「转写」字样注明、1-10 分、≤250 字、严格 JSON 三段（scores/comments/suggestions）
  - `class SiliconFlowTranscript { SiliconFlowTranscript(this.apiKey); Future<String> transcribe(String path); }` — multipart `file` + `model` 字段；非 200 抛异常：401 → `'API key 无效，请在设置页检查'`，429 → `'限流了，请稍后再试'`，其余含状态码
  - `class SiliconFlowReview { SiliconFlowReview(this.apiKey); Future<ReviewResult> review({required String title, required String category, required String transcript}); }` — `buildReviewPrompt` + messages 单轮，`max_tokens: 600`，`parseReview` 解析 `choices[0].message.content`
  - `Future<String?> siliconflowKey()` — 读 SharedPreferences `siliconflow_api_key`

- [ ] **Step 1: 写失败测试**（`test/siliconflow_test.dart`）

```dart
test('parseReview 解析严格 JSON', () {
  final r = parseReview('{"scores":{"内容深度":6},"comments":{"内容深度":"尚可"},'
      '"suggestions":["举具体例子"]}');
  expect(r.scores['内容深度'], 6);
  expect(r.comments['内容深度'], '尚可');
  expect(r.suggestions, ['举具体例子']);
});
test('parseReview 剥 ```json 围栏', () {
  final r = parseReview('```json\n{"scores":{},"comments":{},"suggestions":[]}\n```');
  expect(r.suggestions, isEmpty);
});
test('parseReview 缺 suggestions 键抛 FormatException', () {
  expect(() => parseReview('{"scores":{},"comments":{}}'), throwsFormatException);
});
test('通用类 prompt 含教练四维并注明转写稿', () {
  final p = buildReviewPrompt(title: '你怎么看远程办公？', category: '时事观点', transcript: '大家好');
  expect(p, contains('转写'));
  for (final dim in ['内容深度', '结构清晰', '语言表达', '说服力']) {
    expect(p, contains(dim));
  }
});
test('面试类 prompt 用面试官四维', () {
  final p = buildReviewPrompt(title: '自我介绍', category: '面试模拟', transcript: '面试官好');
  expect(p, contains('切题度'));
  expect(p, contains('STAR'));
  expect(p, contains('说服力'), isFalse);
});
```

- [ ] **Step 2: harness 跑确认失败**（harness 已含 `http` 依赖；`siliconflow.dart` 同步拷入 harness）
- [ ] **Step 3: 实现** `lib/services/siliconflow.dart`：parseReview 先 `_stripFence`（正则剥 ` ```json ` / ` ``` `），jsonDecode 后三键校验；`buildReviewPrompt` 两套模板字符串（维度名与分值规则写死）；`SiliconFlowTranscript.transcribe` 用 `http.MultipartRequest`（`http.MultipartFile.fromPath('file', path)` + `fields['model']`），状态码映射见 Interfaces；`SiliconFlowReview.review` JSON body POST，取 `choices[0].message.content` 喂 `parseReview`；key 读 `SharedPreferences`
- [ ] **Step 4: harness 测试通过**（网络类不做单测，真机联调归 Task 5 手动清单）
- [ ] **Step 5: Commit**

```bash
git add lib/services/siliconflow.dart test/siliconflow_test.dart android/app/src/main/AndroidManifest.xml
git commit -m "feat: 硅基流动转写/评审服务层 + 主 manifest 联网权限

Co-Authored-By: Claude Code <noreply@anthropic.com>"
```

### Task 4: 设置页 + key 存储

**Files:**
- Create: `lib/pages/settings_page.dart`
- Modify: `lib/router.dart`（`GoRoute(path: '/settings', …)`）
- Modify: `lib/pages/home_page.dart`（AppBar `actions` 加齿轮 IconButton → `context.push('/settings')`）

**Interfaces:** Consumes `siliconflowKey()`（Task 3）。Produces: `/settings` 路由；prefs 键 `siliconflow_api_key`。

- [ ] **Step 1: 实现**（UI 任务，无自动化测试）：`SettingsPage` = Scaffold + AppBar('设置') + `TextField(obscureText: true, controller 初始值 await siliconflowKey())` + 保存 FilledButton → `prefs.setString` + SnackBar('已保存')；页脚小字说明 key 获取地址 `cloud.siliconflow.cn`
- [ ] **Step 2: 构建机验证（延迟）**：`flutter analyze` 无新告警；真机点设置→填 key→保存→重进回显
- [ ] **Step 3: Commit** `feat: 设置页与 API key 存储`

### Task 5: TopicSessionPage — 录音 + 倒计时 + 转写评审链路

**Files:**
- Create: `lib/pages/topic_session_page.dart`
- Modify: `lib/data/providers.dart`（加 `attemptCountsProvider` = FutureProvider 包 `db.attemptCounts()`，供本页与 Task 6 列表用）
- Modify: `lib/router.dart`（`/topic-session/:id`）

**Interfaces:**
- Consumes: `topicsProvider`/`Topic`（Task 2）、`SiliconFlowTranscript/Review`、`buildReviewPrompt` 内部复用（Task 3）、`dbProvider.addAttempt/updateAttemptTranscript/updateAttemptReview`（Task 1）、`resolveRecordingPath` 无需（本页录音时自建全路径）
- Produces: `/topic-session/:id` 路由；`attemptCountsProvider`；页面状态机 `idle → recording ⇄ paused → saving → transcribing → reviewing → done|failed(<阶段名>)`；评审完成 `ref.invalidate(attemptCountsProvider)` 与 `ref.invalidate(homeStatsProvider)`

- [ ] **Step 1: 实现**（构建机验证型 UI 任务，结构锁定如下）：
  - 录音复刻 reader_page 模式：`AudioRecorder`，`RecordConfig(encoder: AudioEncoder.aacLc, sampleRate: 44100, numChannels: 1, bitRate: 64000)`，路径 `docsDir/rec_topic_{topicId}_{ts}.m4a`；原生 pause/resume；`_accumulated` 累计时长
  - 布局（Column）：题面 headline + hint（灰小字，可空不渲染）+ **构思提示卡**（可折叠；切入角度 = hint；结构模板 chips：`PREP`（观点→理由→例子→重申）/ `正反合`（正方→反方→平衡点）/ `时间轴`（过去→现在→未来）/ `STAR`（情境→任务→行动→结果，category=='面试模拟' 时默认选中）——点选后显示该模板四步提示行，录音开始后整卡缩成一行当前模板名小字）+ 倒计时大字（`剩余 = timeLimitSec - accumulated.inSeconds`，mm:ss）+ 状态文本 + 控制条（录音大钮 CircleAvatar 30 + 暂停/继续 TextButton，样式照 reader_page:312-330）
  - 停止分支：`accumulated < 30s` → 删音频文件 + SnackBar('不足 30 秒，未保存') 回 idle；≥30s → `addAttempt` 入库拿 id → 进入 pipeline：`transcribing`（SiliconFlowTranscript）→ `updateAttemptTranscript` → `reviewing`（SiliconFlowReview，参数 topic.title/category 与转写文本）→ `updateAttemptReview(jsonEncode ReviewResult)` → `done`；任一步抛异常 → `failed` + SnackBar + 「重试」按钮（attempt 已入库，重试只跑剩余阶段：transcript 已回填则跳过转写）
  - 倒计时归零：自动执行停止分支（等同手动停止，**不丢录音**）；`Timer.periodic(1s)` 驱动，pause 时停表
  - done 态渲染评审卡：四行「维度 x/10 + 点评」+ 「建议」列表 + 「查看历史」→ `/topic-history/{topicId}`
  - 无 key（`siliconflowKey()` 为空）：停止后 SnackBar('未配置 API key') + 「去设置」按钮，attempt 仍入库
- [ ] **Step 2: 构建机验证（延迟，手动清单）**：真机①录 10s 停→不保存 ②录 40s→出评审 ③倒计时走完自动停且录音已保存 ④飞行模式录音→attempt 在历史页可见并可补 ⑤填错 key→报「API key 无效」
- [ ] **Step 3: Commit** `feat: 即兴挑战会话页：限时录音、自动转写与评审`

### Task 6: TopicsPage + 路由 + 首页入口

**Files:**
- Create: `lib/pages/topics_page.dart`
- Modify: `lib/router.dart`（`/topics`）
- Modify: `lib/pages/home_page.dart`（「今日跟读」卡下方加「即兴挑战」入口卡：`dailyTopicPick` 题面 + `FilledButton.tonal('开始挑战')` → `/topic-session/{id}` + 小字按钮「全部话题」→ `/topics`）

**Interfaces:** Consumes `topicsProvider`、`dailyTopicPick`（Task 2）、`attemptCountsProvider`（Task 5 已定义）。Produces `/topics`。

- [ ] **Step 1: 实现**：分类 chips（全部/时事观点/人生哲思/职场成长/面试模拟，选中过滤）；今日推荐置顶卡；题目 ListTile：题面两行截断 + 副标「{category} · {timeLimitSec ~/ 60} 分钟 · 已练 N 次」（N 取 attemptCounts[id] ?? 0）→ 点进会话页
- [ ] **Step 2: 构建机验证（延迟）**：flutter analyze；真机四类过滤、计数显示、入口卡跳转
- [ ] **Step 3: Commit** `feat: 话题列表页与首页即兴挑战入口`

### Task 7: AttemptHistoryPage — 历史回看 + 补转写/补评审

**Files:**
- Create: `lib/pages/topic_history_page.dart`
- Modify: `lib/router.dart`（`/topic-history/:topicId`）
- Modify: `lib/pages/topic_session_page.dart`（done 态「查看历史」按钮已指向此路由，确认即可）

**Interfaces:** Consumes `db.attemptsOf`、`updateAttemptTranscript/updateAttemptReview`（Task 1）、`resolveRecordingPath`（history_page.dart:14，跨页复用或上移到 `lib/services/siliconflow.dart`——由实现者择一，上移则 history_page.dart 同步改 import）、`SiliconFlowTranscript/Review`（Task 3）。Produces `/topic-history/:topicId`。

- [ ] **Step 1: 实现**：列表倒序；每条：播放钮（照抄 history_page 的 `AudioPlayer` + `_playingId` 模式）+ 日期/时长；下方卡片区：transcript 为 null → 「补转写」TextButton（跑转写→回填→接续评审）；transcript 有而 review null → 「补评审」；都齐 → 转写全文 + 评审卡（scores 行 + comments + suggestions），布局与会话页 done 态一致（抽一个共享 widget `_ReviewCard` 放本文件、供两页用或复制，实现者定）
- [ ] **Step 2: 构建机验证（延迟）**：真机播放旧录音、补转写闭环
- [ ] **Step 3: Commit** `feat: 即兴尝试历史页与补转写/补评审`

### Task 8: 真实题库生成（含用户检查点）+ 收尾

**Files:**
- Create: `tools/build_topics.py`
- Replace: `assets/topics.json`（占位 → 真实 ≥100 道）

**Interfaces:** Consumes 环境变量 `SILICONFLOW_API_KEY`（缺省回退 `~/.siliconflow_api_key` 文件）；产出 topics.json schema 同 Task 2（`parseTopics` 必须能解析——本任务收尾测试证明）。

- [ ] **Step 1: 写 `tools/build_topics.py`**（参照 build_materials.py 头注释风格）：`--count N`（每类目标数，默认 25）；经典题种子清单内置（脚本内 dict：经典辩论辩题/演讲题/面试经典题，各 ≥8 道，标注 category），LLM（`kSiliconFlowReviewModel` 同款 DeepSeek Flash）按类补足到 N 并产出 hint；幂等：输出前按 id 去重、四类配额校验
- [ ] **Step 2: 本机生成**：`python3 tools/build_topics.py`（本机有 key 文件）；产出打印四类统计
- [ ] **Step 3: 用户检查点（阻塞步骤）**：把 ≥100 道题目清单（四类分组）展示给用户过目；用户批准后才继续——修改意见就地改脚本重跑
- [ ] **Step 4: 替换 `assets/topics.json` + 验证**：harness 跑 `parseTopics` 解析真实文件（`dart run` 一段内联脚本或临时 test），Expected: 条数 ≥100 且四类各 ≥25
- [ ] **Step 5: Commit** `feat: 种子题库 100+ 道（经典 + LLM 生成）`
- [ ] **Step 6: 构建机收尾清单（延迟）**：`flutter pub get` → `flutter analyze` 零告警 → `flutter test` 全绿 → 真机过 Task 4/5/6/7 手动清单 → `tools/release.py` 先把 `copy` 改 `cp` 再发版

## Self-Review 记录

- Spec 覆盖：设计文档 6 节逐条对到 Task 1-8（数据/题库/服务/设置/会话/列表/历史/收尾）；「必做 INTERNET 权限」在 Task 3；key 不打包由 Global Constraints + Task 3 Step 3 锁定
- 类型一致：`addAttempt/updateAttemptTranscript/updateAttemptReview/attemptsOf/attemptCounts`、`Topic/parseTopics/dailyTopicPick/topicsProvider`、`parseReview/buildReviewPrompt/SiliconFlowTranscript/Review/siliconflowKey` 各任务引用与定义一致
- Review Focus 五条均有归属测试或手动清单（见各 Focus 行尾标注）
