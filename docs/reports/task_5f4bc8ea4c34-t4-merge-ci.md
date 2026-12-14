# T4 合并与 CI 裁决报告（task_5f4bc8ea4c34）

## Merge

- merge commit：`5188596`（merge: T4 短板状态与已改善 wip（工票 #31）），已推 `feat/cross-topic-continuity`，PR #32
- 无冲突（T4 基线即集成分支 tip 656a201），改动：`lib/data/weakness_status.dart`（新，109 行）、`lib/data/providers.dart`、`lib/pages/profile_page.dart`、`test/weakness_status_test.dart`（新，211 行）、`test/profile_weakness_render_test.dart`、`test/weakness_profile_test.dart`

## CI 结果：红

run `49293571374`，job `analyze-test`（151666990876）failure。

- **analyze：0 error，通过**。38 条 issue 全为 info 级（--no-fatal-infos 门不拦），皆为存量 deprecation 噪音（material.dart 弃用等），T4 新文件无任何告警。
- **test：225 passed, 2 failed**——两个失败全部是 T4 新测试自身挂，均在 `test/weakness_status_test.dart`；无既有测试被破坏（b 类为零），无实现逻辑错导致的断言失败（c 类为零，见下）。

## 诊断清单（分类 + 最小修复建议，未实施）

### 1. `窗口内评审乱序输入结果稳定（计数与顺序无关）`（test/weakness_status_test.dart:95）

- 现象：Expected `WeaknessTrend.improving`，Actual `WeaknessTrend.resolved`
- 类别：**(a) T4 新测试自身挂——fixture 与断言矛盾，实现正确**
- 根因：第二循环 fixture 是 `permutations3([miss, old, old])`。按规格 #27 Implementation Decisions 定案「旧评审无 weaknessHits 键按当场未标记=未出现计」，miss + old + old = 3 次没出现 = resolved；而用例意图（对照同文件上一条已通过的 `[hit, old, old]` → improving）是测「旧评审混合的乱序稳定 = 在好转」。fixture 抄错。
- 最小修复：第二循环改为 `permutations3([hit, old, old])`（1 命中 + 2 旧评审 → improving，乱序稳定）。

### 2. `dimReviewSeries：按题 primaryDim 归板块，id 倒序（新→旧）；序列直通 weaknessStatus`（test/weakness_status_test.dart:147）

- 现象：Expected `WeaknessStatus(improving, missed 2/3)`，Actual `<null>`
- 类别：**(a) T4 新测试自身挂——fixture 评审数不足**
- 根因：fixture 里「内容深度」板块的序列只有 2 条评审（attempt 3 miss + attempt 1 hit；attempt 2 属「结构清晰」板块、attempt 4 评审未回填被排除）。`weaknessStatus` 按工票原文「不足 3 次评审返回 null」正确返回 null；断言却期望 3 评审窗口的结果。中间断言 `[isEmpty, [id]]`（恰 2 元素）通过，证实序列确实只有 2 条——实现正确，fixture 缺第三条 miss 评审。
- 最小修复：给 'a' 板块补一条 miss 评审（如 `attempt(5, 'a', review: reviewJson(hits: []))`），序列断言改 `[isEmpty, isEmpty, [id]]`；或贯通断言改期望 `isNull`（但违背用例「直通状态判定」意图，前者更对）。

两处红点均**不涉及实现逻辑错**：`weaknessStatus` 的「旧评审按未出现计」「不足 3 次 null」两分支均符合规格 #27 判定层与工票 #31 原文。

## 三处关键裁量的合规性判断（对照 GLOSSARY 与工票原文）

### 1. 实测题计入板块序列 → 合规，与红无关

GLOSSARY「能力画像」的「实测成绩不进画像」定案（Q17/Q18）针对的是**分数进板块均分**与**处方选题**（spaced_assessment_test 锁定：面试题评审分数不进任何角、metrics 同样排除、实测不进处方）——不是短板状态的命中计数。GLOSSARY「短板」状态判定原文「按该板块最近 3 次评审里这条短板没再出现的次数判」与规格 #27 判定层「该板块（题的 primaryDim）最近 3 次评审」均未设实测排除（只排除排练——听众视角评审不标记短板）。
实现者理由属实：已核实 assets/topics.json 中 primaryDim=应变力的题全部在面试模拟分类（仅 2 题），排除实测会使应变力短板永无状态；且实测走 `_coachPrompt`（仅排练走 `_rehearsalPrompt`），实测评审当场确实带 weaknessHits 标记，计入才有数据闭环。有显式测试锁定（该测试通过）。
遗留建议：GLOSSARY 未明写「实测评评审计入短板状态窗口」，属规格未覆盖处的裁量，方向合理；后续可在「短板」或「实测」条目补一句防误读。

### 2. 「2 命中/3 命中返回 null」→ 不反，合规，与红无关

工票 #31 原文「数这条 id **没再出现的次数**——不足 3 次评审返回 null；**2 次没出现 = 在好转；3 次 = 已改善**」——2/3 数的是没出现次数，不是命中次数。实现 `missed==2 → improving`、`missed==3 → resolved` 与工票及 GLOSSARY 逐字一致。「2 命中/3 命中」换算成没出现次数是 1 次/0 次——短板仍高频出现、无信号不显示，是「不足 3 次不显示」同源的宁缺不残补全（工票未明说 0/1 次没出现的行为），四档测试中 2 命中/3 命中 → null 两档均通过。

### 3. id 与 dim 前缀不符返回 null → 合规，与红无关

规格说的「拒收重试」发生在 LLM 输出校验层：`parseReview` 对 weaknessHits 非法 id 拒收重试（T2/#29）、聚类 v2 板块非法拒收重试——都在有「重试对象」（LLM 调用）的层。`weaknessStatus` 是本地纯函数，前缀不符属「正常路径不可能」的接线错位防御（聚类产出 id 前缀与 dim 一致、weaknessHits 已过格式校验），无重试可言；silent null（宁缺不残、不炸画像页）与仓库既有纪律一致（坏 JSON 跳过、未测角标暂未测量），且有测试锁定（该测试通过）。

## 结论

红点 100% 是 T4 新测试的两处 fixture/断言笔误，实现层未发现违规或逻辑错；三处裁量全部合规。修复面极小（test/weakness_status_test.dart 两行级改动），留给下一位修工执行。
