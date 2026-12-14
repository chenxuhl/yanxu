# code-review 两轴发现修复报告（#27）

基于 `origin/feat/cross-topic-continuity`（3c3cab7）开分支 `fix/code-review`，
只修改任务清单内项目；本机无 Flutter SDK，未跑 `flutter analyze`/`flutter test`，
以静态检查与代码推演代替，CI 待合并后验证。

## 规格轴必修

1. **显式 `"weaknessHits": null` 拒收**（`lib/services/review_result.dart`）：
   `parseReview` 改判键存在性——键缺失仍返回 `null`（旧 JSON 兼容），键存在则
   必须为数组（含显式 `null`），否则抛 `FormatException` 走重试；逐项字符串与
   合法 id 校验不变。测试新增 `siliconflow_test`：
   `T2 weaknessHits 收拒（schema v4，工票 #29） > 显式 null → 整体拒收（键存在必须是数组，规格 #27）`；
   非数组用例补对象形态；缺键→null、非数组字符串→拒收、非法 id→拒收原有用例继续覆盖。
   旧 T2 报告里「显式 null 视同缺失」的历史裁量已被规格 #27 覆盖，报告原文保留为记录。
2. **自选题/实测入口按板块取短板**（`lib/services/prescription.dart`、
   `lib/pages/topic_session_page.dart`）：`weaknessTextFor`（原私有
   `_weaknessTextOf`）公开为唯一取短板规则；新增 `weaknessFocusText` 统一
   「显式短板文字 > 按板块从 v2 清单取第一条 > kDimFocus > null（无标签题不渲染）」。
   会话页 idle 准备单在 `widget.weaknessText == null` 时从
   `weaknessProfileV2Provider` 按 `topic.primaryDim` 取短板。测试新增
   `topic_flow_test::自选题入口：路由未带 weaknessText → 按板块取 v2 短板第一条`；
   原无短板用例改名 `本次重点 v2 无短板（null）→ 回退板块通用文案（kDimFocus 兜底）`
   并补 `weaknessProfileV2Provider` override。`topic_flow_test`、
   `topic_duration_test`、`rehearsal_test` 所有渲染会话页的测试容器均按
   AGENTS.md 纪律补齐 `weaknessProfileV2Provider` override，避免 prefs 异步挂死。
   另在 `prescription_test` 补纯函数用例：
   `weaknessTextFor：按板块取清单序第一条，缺板块/空清单 → null`、
   `weaknessFocusText：显式 > v2 板块短板 > kDimFocus；无标签且无短板 → null`。

## 规格轴 scope creep

3. **过程报告归位**：`git mv .t2-weakness-hits-report.md → docs/reports/t2-weakness-hits-report.md`、
   `.t3-prescription-weakness-report.md → docs/reports/t3-prescription-weakness-report.md`；
   移除 t2 报告第 26 行行尾空白，`git diff --check` 干净。

## GLOSSARY Avoid 词

4. 文档注释「弱点画像」改「短板聚类」：`lib/services/siliconflow.dart`（短板聚类 v2）、
   `lib/services/weakness_profile.dart`（短板聚类数据层）；`test/weakness_profile_test.dart`
   顶部同类注释一并收口。标识符/文件名不动。

## Standards 轴低风险 smell

5. **回退规则收口**：`Prescription.displayFocus`（`weaknessText ?? focus`）替代
   `home_page.dart` 与 `topic_session_page.dart` done 态两处重复；会话页 idle
   的「显式短板 > v2 板块 > kDimFocus」收进 `weaknessFocusText`。新增用例
   `prescription_test::Prescription.displayFocus：有短板显短板，无短板回退 focus`。
6. **删除无调用方兼容分支**：`rg "drill432"` 确认无调用方使用旧 String 路由
   extra；`lib/router.dart` 删除 `extra == 'drill432'` 分支，非
   `TopicSessionArgs` 一律回落默认参数，并同步 `TopicSessionArgs` 注释。

## 未做（判断级 smell，按任务仅记录）

- smell 3：`WeaknessStatus` 三字段冗余（`window` 恒 3、`missed` 由 `trend`
  决定）；`WeaknessEntry.dim` 与 `id` 板块前缀重复表达同一事实——不动。
- smell 4：`profile_page.dart::_weakCard` 在页面装配 `statuses` / 调
  `weaknessStatus` 的状态装配设计——不动。

## 静态检查与 CI

- 已跑 `python3 tools/check_utf8.py`（`[ok] utf-8`）、
  `python3 tools/check_typography.py`（`[ok] typography`）、`git diff --check`（干净）。
- 未跑 `flutter analyze` / `flutter test`：本机无 Flutter SDK。合并回
  `feat/cross-topic-continuity` 后由协调者确认 CI 两门全绿。
