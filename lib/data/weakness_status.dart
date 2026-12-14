import 'db.dart';
import 'topics.dart' show Topic, kRehearsalIdPrefix;
import '../services/review_result.dart';

/// 短板状态判定（T4，工票 #31——GLOSSARY「短板」时间维度与状态判定段）。
/// 纯函数模块（无 IO/网络），形态与导出纪律对齐 practice_progress：
/// weaknessStatus 判趋势，dimReviewSeries 把落库尝试按板块归成评审序列。
/// 状态每次构建时算、不持久化——已改善保留到下次聚类重算，
/// 重算后不在清单就走（不存历史，让它「被看见地消失」）。

/// 状态窗口：该板块最近 3 次评审（GLOSSARY 定案，勿调）。
const kWeaknessStatusWindow = 3;

/// 短板趋势（窗口内没出现次数分档）：
/// [improving] 在好转（2 次没出现）；[resolved] 已改善（3 次都没出现）。
enum WeaknessTrend { improving, resolved }

/// weaknessStatus 的返回值：趋势 + 计数对（missed/window）——
/// UI 的事实文案「最近 3 次里 2 次没再出现」按计数拼装，不另存文案。
class WeaknessStatus {
  final WeaknessTrend trend;

  /// 窗口内没出现次数（improving = 2 / resolved = 3）。
  final int missed;

  /// 窗口大小（恒 kWeaknessStatusWindow，单出供文案拼装）。
  final int window;

  const WeaknessStatus({
    required this.trend,
    required this.missed,
    required this.window,
  });

  @override
  bool operator ==(Object other) =>
      other is WeaknessStatus &&
      other.trend == trend &&
      other.missed == missed &&
      other.window == window;

  @override
  int get hashCode => Object.hash(trend, missed, window);

  @override
  String toString() => 'WeaknessStatus(${trend.name}, missed $missed/$window)';
}

/// 该板块最近 [kWeaknessStatusWindow] 次评审里这条短板没再出现的次数判趋势：
/// 2 次 = 在好转、3 次 = 已改善；不足 3 次评审（数据不足不显示）或
/// 仍高频出现（≤1 次没出现，无信号）→ null。
/// [reviews] 该板块评审序列、新→旧（取前 3 条为窗口；不足 3 条 → null）。
/// 旧评审（无 weaknessHits 键）按「当场未标记 = 未出现」计入——
/// 规格定案（#27 Implementation Decisions）：与 v4 新数据混合不做区分。
/// [dim] 与 [weaknessId] 前缀不符（正常路径不可能——WeaknessEntry 与
/// weaknessHits 解析时都校验过）→ null，宁缺不残（状态是显示性信号，
/// 接线错位静默降级，不炸页面）。
WeaknessStatus? weaknessStatus({
  required String weaknessId,
  required String dim,
  required List<ReviewResult> reviews,
}) {
  if (!weaknessId.startsWith('$dim-')) return null;
  final window = reviews.take(kWeaknessStatusWindow).toList();
  if (window.length < kWeaknessStatusWindow) return null;
  final missed = window
      .where((r) => r.weaknessHits == null || !r.weaknessHits!.contains(weaknessId))
      .length;
  if (missed < 2) return null;
  return WeaknessStatus(
    trend: missed == 2 ? WeaknessTrend.improving : WeaknessTrend.resolved,
    missed: missed,
    window: kWeaknessStatusWindow,
  );
}

/// 各板块评审序列（weaknessStatus 的数据接线，规格 #27 判定层）：
/// dim → 该板块评审（新→旧，按 attempt id 倒序——时间戳秒级不可靠，
/// 与 collectSuggestions / attemptsOf 同口径）。
/// 板块归属 = 题的 primaryDim（规格定案）：无标签题、已不在话题清单的题
/// 不计入；真实排练（real- 前缀）的评审是听众视角、从不标记短板，
/// 不计入（collectSuggestions 同款排除）；实测（面试）题照常计入——
/// 其评审当场同样被标记（应变力板块只有实测题，排除会让该板块永无状态）。
/// 坏 review JSON 跳过（宁缺不残，同 abilityProfile）。
Map<String, List<ReviewResult>> dimReviewSeries({
  required List<SpeechAttempt> attempts,
  required List<Topic> topics,
}) {
  // 题板块查表：同 id 首个优先（allTopics 自定义在前，与 findTopic 同序）
  final dimOf = <String, String?>{};
  for (final t in topics) {
    dimOf.putIfAbsent(t.id, () => t.primaryDim);
  }
  final out = <String, List<ReviewResult>>{};
  final rows = [...attempts]..sort((a, b) => b.id.compareTo(a.id));
  for (final a in rows) {
    final raw = a.review;
    if (raw == null) continue;
    if (a.topicId.startsWith(kRehearsalIdPrefix)) continue;
    final dim = dimOf[a.topicId];
    if (dim == null) continue;
    try {
      (out[dim] ??= []).add(parseReview(raw));
    } catch (_) {
      continue;
    }
  }
  return out;
}
