# T2 实现报告：评审当场标记 weaknessHits（schema v4）

工票 #29（规格 #27 效果线第二张）。分支 `feat/t2-weakness-hits`，基于
`feat/cross-topic-continuity`（T1 merge 694bec6 之后）。

## 做了什么

1. **prompt（`lib/services/siliconflow.dart`）**：`_coachPrompt` 的
   weaknessBlock 从「参考性提示」升级为「逐条标记」——清单非空时注入带 id 的
   短板清单（T1 的 `WeaknessEntry`，`- id（板块）：文字` 一条一行），同一份
   清单两用合并为一个 block：①要求把本次转写稿中又出现的短板 id 放进输出
   JSON 的 `weaknessHits` 数组（一条都没出现输出空数组）；②保留参考用法
   （重点检查改善 + **focus 优先从本次出现的短板里选**，#21 定案，新毛病照选）。
   输出 schema 键数随之条件化：清单空 = 六键（与 v3 同形），非空 = 七键
   （追加 weaknessHits 键说明）。清单为空时整段与输出要求都不出现。
   `kPromptVersion` v3 → v4。
2. **schema（`lib/services/review_result.dart`）**：`ReviewResult` 加可选
   `weaknessHits`（`List<String>?`）。`parseReview`：无键 → null（v3 及更早
   旧 JSON 兼容，零迁移）；键存在 → 必须是字符串列表且逐项为合法短板 id 格
   式，任一不过整体拒收（FormatException → 上层重试）。id 格式校验的唯一来
   源是新增公开函数 `isValidWeaknessId`（「板块-序号」，板块 ∈ kRadarDims、
   序号正整数）；`weakness_profile.dart` 的聚类校验改为共用它（原手写判断
   行为等价收编，两处规则不容漂移）。
3. **注入链**：`buildReviewPrompt` / `SiliconFlowReview.review` /
   `AttemptPipeline.run` 的 `weaknesses` 参数类型 `List<String>` →
   `List<WeaknessEntry>`；两个调用点（`topic_session_page` /
   `topic_history_page` 的管线调用）改读 `weaknessProfileV2Provider`。
   `weaknessProfileProvider`（List<String> 旧出口）保持不动，其剩余消费者
   （画像短板卡、练前准备单「本次重点」）归 T3。`encodeReview` 对称写入
   `weaknessHits`（null 不写键，与 v3 旧格式同形）。
4. **不动项**：排练路径 `_rehearsalPrompt`（无短板段，测试有回归锁）、
   `previous.focus` 同题注入逻辑（prevBlock 原样）、`ReviewCard`（T4）、
   `prescription.dart`（T3）。

## parse 层对非法 id 的裁量（工票留给实现者判断，定案如下）

- **格式非法 → 整体拒收重试**（同「分值必须整数」纪律）：键存在但非数组、
  条目非字符串、条目不是合法「板块-序号」格式，一律 FormatException。理由：
  工票 #29 正文与规格 #27 均写明「存在但含非法 id → 整体拒收重试」，宽容
  丢弃（照 `_parseHighlights` 的样式）会违背该纪律，且命中列表是状态判定
  （T3 `weaknessStatus`）的输入，残缺数据比缺数据危害大。
- **id 是否在当次注入清单内不由 parse 判**（任务说明明确）：格式合法但不在
  清单内的 id 照收，语义归调用方（T3 判定层）处理。
- **键显式为 JSON null → 视同缺失返回 null**：与「旧 JSON 无键」同一兼容
  语义，null 不携带坏数据，不触发重试。
- **追问轮不透传**：`SiliconFlowFollowup.review` 构造 ReviewResult 时不含
  weaknessHits——该路 prompt 从不注入清单，模型自发的标记无从对照，不可信
  不入库。

## 验收标准 ↔ 测试对照

| 工票 #29 验收标准 | 测试（文件::用例名） |
| --- | --- |
| 清单非空时 prompt 含带 id 清单与 weaknessHits 输出要求 | `siliconflow_test::T2 短板清单注入：带 id 清单 + weaknessHits 输出要求（两用合并一个 block）`；`attempt_pipeline_test::Q2/T2 prompt 注入：短板清单带 id 进场（当场标记 + 重点检查）` |
| 清单为空时无此段、输出要求也不出现 | `siliconflow_test::T2 清单为空：无短板段、无 weaknessHits 输出要求`（含六键回归）；上两测后半段负断言 |
| 含合法 weaknessHits → 解析为该列表 | `siliconflow_test::T2 weaknessHits 收拒 > 合法 id 列表 → 解析为该列表`；`> 空数组 → 空列表` |
| 无该键 → null（旧 JSON 兼容，显式用例） | `siliconflow_test::> 无该键 → null（旧 JSON 兼容，显式用例）`；`> v3 旧评审（带 meta 无 weaknessHits）：解析照常、值为 null`；`attempt_pipeline_test::T2：weaknessHits 往返对称；旧数据无键 → null` |
| 含非法 id → FormatException 走重试 | `siliconflow_test::> 键存在但非数组 / 条目非字符串 / 条目 id 格式非法 → 整体拒收` |
| promptVersion 标记 v4；旧评审无键行为有显式测试 | `siliconflow_test::promptVersion v4：…`；v3 旧评审用例（上行） |
| 排练 prompt 不含短板段（回归锁） | `rehearsal_test::排练 prompt：听众三问两轴，不混入教练六轴/画像/练前目标`（断言 `【用户短板清单】`/`weaknessHits` 不出现，且传入了 v2 清单证明被忽略） |
| 测试不依赖网络与 key | 全部为纯函数/纯 Dart 用例（沿用 parseReview/buildReviewPrompt 接缝），无 MockClient 之外的网络 |
| flutter analyze 0 error | 本机无 Flutter SDK，未跑；以 CI 为准（见下） |

附带锁：`siliconflow_test::短板 id 格式唯一校验源：isValidWeaknessId`（聚类
与 weaknessHits 共用一份规则）。净新增 12 个用例（siliconflow_test 11 +
attempt_pipeline_test 1），另改写 2 个旧用例适配 v2 参数（rehearsal 回归锁、
attempt_pipeline Q2 注入）。

## 偏离决定

- **动了 `lib/pages/` 两处注入行**：任务红线说「不动 lib/pages/（T3 范围）」，
  但第 4 条又要求「调用方把 v2 清单传进 review——消费者改用
  weaknessProfileV2Provider」；`run()` 参数类型切 `List<WeaknessEntry>` 后
  调用点不改则编译不过。裁量：只改两页各 1 行注入调用（
  `topic_session_page` / `topic_history_page`），不碰任何 T3 UI（练前准备单
  「本次重点」、画像短板卡、prescription）。红线冲突与处理已在此记录。
- **追问轮丢字段**（见上「裁量」）与 **显式 null 视同缺失**：工票未覆盖的
  边角，按向后兼容优先处理。

## TDD 与 CI 说明

本机无 Flutter SDK，红-绿循环以推演代替：先写用例再写实现，逐条手工核对
断言与实现产出的包含/不包含关系（含旧用例的兼容路径）；静态检查做了
UTF-8/无 BOM/无 CRLF、括号平衡（剥离字符串与注释后对比基线）、
`tools/check_typography.py` 规则（页面无裸 fontSize/w700，未触碰）。
**CI 待跑**：分支已推送并并入集成分支 tip；`flutter test`（全量）与
`flutter analyze`（0 error 门）以 draft PR #32 的 CI 为准，本报告落库时
CI 尚未回绿，需 merge 后人工确认。规格 #27 附注：prompt v4 上线后头几次
评审建议人工抽查 weaknessHits 标记得准不准（LLM 行为变更）。

## 提交

- `feat: 评审 schema v4——weaknessHits 可选键收拒、短板 id 格式校验唯一源 (#29)`
- `feat: 评审 prompt v4——短板清单带 id 进场要求输出 weaknessHits、注入链切 v2 (#29)`
- `docs: T2 实现报告——验收对照、parse 裁量与接线偏离记录 (#29)`（本文件，T1 报告未入库的教训不重犯）
