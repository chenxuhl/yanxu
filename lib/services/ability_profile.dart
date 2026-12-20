import 'fluency_meter.dart';
import 'review_result.dart';
import '../data/db.dart';

/// 能力画像（GLOSSARY）：打分四角取每角最近 5 次评审均分；样本不足如实标注。
/// 客观两角（吐字/流畅）测量未落地（v0.12/v0.13），恒 null → UI 标「暂未测量」。
/// 旧轴名（语言表达/说服力/面试四维）不参与任何角；坏 review JSON 跳过不炸。
class DimProfile {
  final String dim;

  /// 最近 recentN 次均分；无样本为 null。
  final double? avg;

  /// 参与均分的样本数（≤ recentN）。
  final int samples;

  const DimProfile(this.dim, this.avg, this.samples);
}

class AbilityProfile {
  /// 六角全有 key（打分角可能 avg=null）。
  final Map<String, DimProfile> dims;

  /// 任一打分角有样本即 true；false = 全新用户。
  final bool hasData;

  const AbilityProfile({required this.dims, required this.hasData});

  DimProfile? dimOf(String dim) => dims[dim];
}

DimProfile _profileOf(String dim, List<int> scores) {
  if (scores.isEmpty) return DimProfile(dim, null, 0);
  return DimProfile(
      dim, scores.reduce((a, b) => a + b) / scores.length, scores.length);
}

/// 进画像/进趋势的有效尝试：实测题（面试模拟）与真实排练不进——评分轴不同，
/// 混入会拉偏板块均分（GLOSSARY 实测/真实排练）。口径唯一定义处。
List<SpeechAttempt> effectiveAttempts(List<SpeechAttempt> attempts,
        {Set<String> excludedTopicIds = const {}}) =>
    [
      for (final a in attempts)
        if (!excludedTopicIds.contains(a.topicId)) a
    ];

/// [attempts] 新→旧任意顺序均可（内部按评分出现次序截断 recentN——
/// 调用方传新→旧时即「最近 N 次」）。纯函数，无 IO。
/// 表达流畅角：带 metrics 的尝试（录音即测，不等评审）fluency 最近 N 个均值（v0.12）。
/// 吐字清晰角：跟读录音的 accuracy（转写比对近似，v0.13）最近 N 个均值。
/// [excludedTopicIds] 实测题（面试，Q17/Q18）+ 真实排练：成绩不进画像。
AbilityProfile abilityProfile(List<SpeechAttempt> attempts,
    {List<Recording> recordings = const [],
    Set<String> excludedTopicIds = const {},
    int recentN = 5}) {
  final per = {for (final d in kCapabilityDims) d: <int>[]};
  final fluency = <double>[];
  final accuracy = <double>[];
  var seen = 0;
  for (final a in effectiveAttempts(attempts,
      excludedTopicIds: excludedTopicIds)) {
    final m = FluencyStats.parse(a.metrics);
    if (m != null && m.totalSec >= 30 && fluency.length < recentN) {
      fluency.add(m.fluency);
    }
    final raw = a.review;
    if (raw == null) continue;
    try {
      final r = parseReview(raw);
      for (final e in r.scores.entries) {
        final list = per[e.key];
        if (list != null && list.length < recentN) list.add(e.value);
      }
      seen++;
    } catch (_) {
      // 坏 JSON：跳过（宁缺不残）
    }
  }
  for (final rec in recordings) {
    final acc = rec.accuracy;
    if (acc != null && rec.durationSec >= 10 && accuracy.length < recentN) {
      accuracy.add(acc);
    }
  }
  double? avgOf(List<double> v) =>
      v.isEmpty ? null : v.reduce((a, b) => a + b) / v.length;
  final dims = <String, DimProfile>{
    for (final e in per.entries) e.key: _profileOf(e.key, e.value),
    '吐字清晰':
        DimProfile('吐字清晰', avgOf(accuracy), accuracy.length), // v0.13 近似
    '表达流畅': DimProfile('表达流畅', avgOf(fluency), fluency.length),
  };
  return AbilityProfile(
      dims: dims, hasData: seen > 0 || fluency.isNotEmpty || accuracy.isNotEmpty);
}

/// 单维质量趋势行（v0.18 grilling 定案）：近 5 次 vs 前 5 次滑动均分对比。
class QualityTrend {
  final String dim;
  final double recentAvg;
  final double prevAvg;
  const QualityTrend(this.dim, this.recentAvg, this.prevAvg);
  double get delta => recentAvg - prevAvg;
}

/// 质量趋势（GLOSSARY「进度卡」延伸）：每维「近 windowN 次 vs 前 windowN 次」
/// 滑动均分。近窗样本 <4 或无前期样本的维度沉默（宁缺不残——LLM 单次评分
/// 噪声大，只给够格的维度出结论）。
/// [attempts] 全表倒序（新→旧），与 abilityProfile 同口径：实测题与真实排练
/// （[excludedTopicIds]）不参与、坏 JSON 跳过。
List<QualityTrend> qualityTrend(List<SpeechAttempt> attempts,
    {Set<String> excludedTopicIds = const {}, int windowN = 5}) {
  final per = {for (final d in kCapabilityDims) d: <int>[]};
  for (final a in effectiveAttempts(attempts,
      excludedTopicIds: excludedTopicIds)) {
    final raw = a.review;
    if (raw == null) continue;
    try {
      final r = parseReview(raw);
      for (final e in r.scores.entries) {
        final list = per[e.key];
        if (list != null && list.length < windowN * 2) list.add(e.value);
      }
    } catch (_) {
      // 坏 JSON：跳过（宁缺不残）
    }
  }
  final out = <QualityTrend>[];
  double avg(List<int> v) => v.reduce((a, b) => a + b) / v.length;
  for (final d in kCapabilityDims) {
    final s = per[d]!;
    final recent = s.take(windowN).toList();
    final prev = s.skip(windowN).toList();
    if (recent.length < 4 || prev.isEmpty) continue;
    out.add(QualityTrend(d, avg(recent), avg(prev)));
  }
  return out;
}
