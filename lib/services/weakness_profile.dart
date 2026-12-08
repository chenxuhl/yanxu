import 'review_result.dart';
import '../data/db.dart';
import '../data/topics.dart' show kRehearsalIdPrefix;

/// 弱点画像数据层（GLOSSARY「弱点画像」）：聚合历次评审建议，LLM 聚类结果缓存。
/// 聚类本身在 SiliconFlowProfileGen（service 层）；本文件只管收集与缓存戳。

const kWeaknessKey = 'weakness_profile_v1';
const kWeaknessCountKey = 'weakness_profile_attempt_count';

/// 建议不足此数不算画像（3 次以下没有「共性」可言）。
const kWeaknessMinReviews = 3;

/// 从尝试列表收集历次改进建议：按 id 降序（新→旧），坏 JSON 跳过，封顶 40 条。
/// 真实排练（GLOSSARY）的建议是任务特定的（如「延到哪天没说」），
/// 不是共性训练短板，不进聚类。
List<String> collectSuggestions(List<SpeechAttempt> attempts) {
  final rows = [...attempts]
    ..sort((a, b) => b.id.compareTo(a.id));
  final out = <String>[];
  for (final a in rows) {
    if (a.topicId.startsWith(kRehearsalIdPrefix)) continue;
    final raw = a.review;
    if (raw == null) continue;
    try {
      out.addAll(parseReview(raw).suggestions);
    } catch (_) {
      continue;
    }
    if (out.length >= 40) break;
  }
  return out.take(40).toList();
}
