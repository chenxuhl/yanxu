# T3 实现报告：处方按板块带短板进练前重点

工票 #30（规格 #27 效果线第三张）。分支 `feat/t3-prescription-weakness-v2`，
基于 `feat/cross-topic-continuity`（T2 merge 901329f）。

## 接手背景与抢救裁决

前一实现者中断于未提交状态（旧 worktree `impl-t3`，检出基线 694bec6 =
T1 之后、T2 之前）。本票新开分支基于集成分支 tip 901329f，从旧 worktree
**逐文件**抢救真实现：其未提交 diff（对它自己的 HEAD 694bec6）恰好只含
T3 相关 10 个文件；T2 域文件（review_result / siliconflow /
weakness_profile / attempt_pipeline / siliconflow_test / rehearsal_test /
.t2 报告）在旧 worktree 的未提交区**并未被改动**——「假 diff」只会在把旧
worktree 文件与集成分支直接对比时出现（那实际是 T2 内容的「回退」）。本
流程结构性规避了它：新分支从 901329f 起，T2 域文件一字未碰（与集成分支
identical）。

| 旧 worktree 文件 | 裁定 | 处理 |
| --- | --- | --- |
| `lib/services/prescription.dart`（+28） | 真实现：`weaknessText` 字段 + `weaknesses` 入参 + `_weaknessTextOf` | 全量采纳（与旧 worktree 字节同） |
| `lib/data/providers.dart`（处方两 provider 接线） | 真实现：`weaknessProfileV2Provider` 随行传进 `prescribe` | 采纳 hunk；`weaknessProfileProvider` 注释保留 T2 版语义并按 T3 后现状改写（见偏离 2） |
| `lib/pages/topic_session_page.dart`（+35） | 真实现：`TopicSessionArgs`、「本次重点」改渲染处方字段、done 卡与「接下来」路由 | 采纳全部 hunk；T2 的管线 `weaknessProfileV2Provider` 注入行（行 324）保持集成分支版 |
| `lib/pages/profile_page.dart`（+8） | 真实现：`_train` 传 v2 清单 + args 路由 | 全量采纳（字节同） |
| `lib/pages/home_page.dart`（+9，任务标注「来路不明」） | 逐行裁决：全部 hunk 是 T3 接线——处方卡路由 extra 换 `TopicSessionArgs`、卡面「练前重点」渲染 `weaknessText ?? focus`；无测试专用 hack、无越界改动 | 全量采纳（字节同） |
| `lib/router.dart`（+17，任务标注「来路不明」） | 逐行裁决：`/topic-session/:id` 的 extra 从裸 `'drill432'` 字符串升级为结构化 `TopicSessionArgs`（承载短板文字的必经之路），旧字符串值保持兼容 | 全量采纳（字节同） |
| `test/prescription_test.dart`（+127） | 真实现：8 个纯函数用例（有/无短板、排序稳定、forceDim、432/跟读/coldStart 分支） | 全量采纳（字节同） |
| `test/prescription_provider_test.dart`（新文件） | 真实现：provider 接线锁 | 采纳 + 追加 1 个 `nextPrescriptionProvider` 用例（见偏离 1） |
| `test/topic_flow_test.dart`（+84） | 真实现：会话页「本次重点」三态（有短板/无短板回退/空态不渲染），改写旧「画像短板」用例 | 全量采纳（字节同） |
| `test/home_widget_test.dart`（+44） | 真实现：首页处方卡 provider→prescribe→渲染贯穿锁 | 全量采纳（字节同） |
| T2 域 7 文件（见上） | 假 diff 风险源 | **未采纳**：新分支基于 901329f，这些文件与集成分支完全一致 |

## 做了什么

1. **`Prescription` 结构（`lib/services/prescription.dart`）**：加可空
   `weaknessText` 字段（该板块第一条短板文字；null = 无短板 → UI 回退
   兜底）；`prescribe` 加可选 `weaknesses` 入参（T1 的 `WeaknessEntry`
   v2 结构化清单）。私有 `_weaknessTextOf`：按板块取清单序第一条
   （清单序稳定 → 同输入同结果，防抖动），板块无短板/清单空/null 入参
   → null。五个返回点（coldStart 回落、跟读、4/3/2、常规、打分角全无题
   回落）全部填字段。`kDimFocus` 语义退为兜底（v0.11 注释里「后续可按
   短板个性化」的预留在此兑现）。**选题规则零改动**：candidates 排序
   （最弱角优先/并列固定序）、题池过滤、coldStart 门、间隔重练、skip
   一概未触碰——`weaknesses` 只消费选角结果。
2. **provider 接线（`lib/data/providers.dart`）**：`prescriptionProvider`
   （首页处方卡）与 `nextPrescriptionProvider`（done 态「接下来」卡）
   都 `await ref.watch(weaknessProfileV2Provider.future)` 传进 `prescribe`。
   v2 失败/为 null 时 prescribe 拿到 null → 回退兜底，处方链路不阻塞
   （沿用聚类失败不阻塞练习的回退语义）。旧出口 `weaknessProfileProvider`
   不删：画像短板卡仍是其消费者（迁 v2 归 T4 状态行），仅更新注释。
3. **路由（`lib/router.dart` + 三调用页）**：`/topic-session/:id` 的
   extra 统一为 `TopicSessionArgs{drill432, weaknessText}`（新公开小类，
   放会话页文件顶部）；旧字符串 `'drill432'` 仍兼容（读作
   drill432=true），无 extra 全默认。三处方出口（首页处方卡、done 态
   「接下来」卡、画像页「练这个」）都改传 args；自选题入口（话题列表/
   实测/排练）不传 extra → 无短板入参，回退板块通用文案。
4. **渲染（`lib/pages/topic_session_page.dart`）**：idle 练前准备单
   「本次重点」退役固定取 `weaknesses.first` 的旧路径（对该 provider 的
   watch 一并退役），改 `widget.weaknessText ?? kDimFocus[题板块]`；无
   短板入参且题无标签 → 不渲染该行（空态与旧「清单空不渲染」行为同形）。
   排练题不渲染（原行为保留）。done 态「接下来」卡「练前重点」与首页
   处方卡同步渲染 `weaknessText ?? focus`。

## 验收标准 ↔ 测试对照

| 工票 #30 验收标准 | 测试（文件::用例名） |
| --- | --- |
| 选中板块有短板 → 练前重点 = 该板块短板文字；多条取第一条（排序稳定防抖动） | `prescription_test::选中板块有短板 → weaknessText 取该板块第一条`；`::同输入两次调用短板一致（排序稳定，防抖动）`；`::forceDim 指定板块有短板 → 带该板块短板`；`prescription_provider_test::prescriptionProvider：v2 清单传进 prescribe，短板带进字段` |
| 选中板块无短板 / 清单为空 → 回退 kDimFocus 通用文案（现有行为保留） | `prescription_test::选中板块无短板 → weaknessText 空，回退板块通用文案`；`::清单为空或不传 → weaknessText 空（现有行为保留）`；`prescription_provider_test::prescriptionProvider：v2 为 null（无清单）→ 处方照常，短板字段空`；`topic_flow_test::本次重点无短板 → 回退板块通用文案（kDimFocus 兜底）` |
| `Prescription` 新字段贯穿到会话页「本次重点」；空态与无短板态渲染不回归 | `topic_flow_test::练前准备单：处方短板带进「本次重点」（④restyle 收编 → #30 改写）`；`::本次重点空态：无短板入参与无标签题 → 不渲染该行（不回归）`；`home_widget_test::处方卡：短板带进练前重点（provider→prescribe 贯穿）`；`prescription_provider_test::nextPrescriptionProvider：done 态「接下来」链同样带短板（排除刚练的题）` |
| 既有处方选题规则全部不回归（最弱角/并列固定序/coldStart/间隔重练） | 既有 17 个用例原样全绿续写（diff 未触碰）；新增分支锁：`prescription_test::表达流畅最弱出 4/3/2 → 短板取表达流畅板块（题的标签不干扰）`、`::吐字清晰出跟读素材 → 短板带进跟读处方`、`::coldStart：回落题板块无短板 → 空态不炸、回退通用文案`、provider 测试的排除刚练题断言 |
| mock 纪律：不依赖网络与 key；widget 测试 override 相应 provider | 全部新用例走纯函数/纯 provider/widget override（`dbProvider` + `topicsProvider` + `materialsProvider`/`fakeMaterials` + `weaknessProfileV2Provider.overrideWith`），零网络零 key；素材/题库直接 override（不依赖 asset mock，跨用例失灵教训） |
| `flutter analyze` 0 error；`flutter test` 全绿 | 本机无 Flutter SDK，未跑；以 CI 为准（见「TDD 与 CI 说明」） |

净新增 14 个用例（prescription_test 8 + prescription_provider_test 3 +
topic_flow_test 2 + home_widget_test 1），另改写 1 个旧用例
（topic_flow「练前准备单」：从 override 旧出口清单改为构造参数注入——
旧路径本身已退役）。

## 偏离决定

1. **追加 `nextPrescriptionProvider` 接线测试**（前人遗留缺口）：done 态
   「接下来」卡的 v2 随行接线在抢救件里无任何测试锁定，照
   `prescription_provider_test` 同型补 1 例（纯 provider，无 widget），
   同时锁「排除刚练的题」的选题回归。
2. **`weaknessProfileProvider` 注释改写**：T2 版注释说「练前准备单本次
   重点随 T3 迁 v2」——T3 实际路线是经 `prescribe` 的 `weaknessText`
   字段间接消费 v2（不再直接 watch 该出口），按现状改写注释为「剩余
   消费者=画像短板卡，随 T4 状态行迁 v2」。provider 本体不删不动
   （任务红线：留给 T4）。
3. **`home_page.dart` / `router.dart` 采纳为真实现**：任务标注「来路不
   明、大概率临时接线」，逐行裁决结论是 T3 必需件——短板文字要经路由
   extra 进会话页，裸 `'drill432'` 字符串装不下第二个字段，
   `TopicSessionArgs` 是最小结构化升级且保留旧值兼容；非测试专用 hack
   （无测试引用其内部细节，测试走构造参数或 provider override）。
4. **画像页 `_train` 用 `ref.read(...).valueOrNull` 而非 `await .future`**：
   抢救件原样保留。理由：与 T2 管线注入的同款一次性读法一致（交互路径
   不阻塞在可能触发的 LLM 重聚类上）；画像页自身 watch 的短板卡可见即
   v2 已解析。竞态窗口（v2 尚在算时点「练这个」）表现为回退兜底文案，
   属验收标准内的合法行为。
5. **跟读处方带字段但不渲染**：`吐字清晰 → 跟读素材` 分支的
   `weaknessText` 照填（有测试锁），跟读页本就无「练前重点」行，不在
   本票渲染范围。

## TDD 与 CI 说明

本机无 Flutter SDK，红-绿循环以推演代替：每条断言对照 `prescribe`/
渲染代码逐路径手工核对（含 coldStart 三种回落、forceDim、4/3/2 与跟读
分支、coldStart 两侧 dim/weaknessText 一致性、provider 依赖链
allTopics→topics/custom(db)→materials→画像(db)→v2(override) 全覆盖
无未 mock 依赖）。静态检查已跑：UTF-8/无 BOM/无 CRLF、括号平衡（剥离
字符串与注释后逐文件比对）、`tools/check_typography.py`（页面无裸
fontSize/w700，[ok]）。**CI 待跑**：分支推送并并入集成分支 tip 后，以
draft PR #32 的 `flutter analyze --no-fatal-infos`（0 error 门）与
`flutter test`（全量）为准，本报告落库时 CI 尚未回绿，需 merge 后人工
确认。旧 worktree `impl-t3` 保持原样未动（其未提交状态留作痕迹）。

## 提交

- `feat: 处方带板块短板——Prescription.weaknessText 与 prescribe v2 清单入参 (#30)`
- `feat: 短板经处方贯穿练前重点——provider 接线、路由 args 与会话页渲染 (#30)`
- `docs: T3 实现报告——验收对照与旧 worktree 抢救裁决 (#30)`（本文件）
