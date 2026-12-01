import '../services/review_result.dart';
import 'db.dart';

/// 挑战进步统计：录音库概览卡用。纯函数，输入按 id 倒序（最新在前）。
class ChallengeStats {
  final int totalAttempts;
  final int totalSec;
  final int topicsTouched;

  /// 本周挑战次数（周一为一周之始）。
  final int weekAttempts;

  /// 有评审尝试的四维均分再求均值；无任何评审为 null。
  final double? avgScore;

  /// 最近 recentN 次均分 − 更早均分；任一侧无样本为 null（>0 即在进步）。
  final double? recentDelta;

  const ChallengeStats({
    required this.totalAttempts,
    required this.totalSec,
    required this.topicsTouched,
    required this.weekAttempts,
    required this.avgScore,
    required this.recentDelta,
  });
}

/// 单次尝试的四维均分；无评审或评审 JSON 损坏返回 null（坏数据不炸统计）。
double? attemptOverallScore(SpeechAttempt a) {
  final raw = a.review;
  if (raw == null) return null;
  try {
    final r = parseReview(raw);
    if (r.scores.isEmpty) return null;
    return r.scores.values.reduce((a, b) => a + b) / r.scores.length;
  } catch (_) {
    return null;
  }
}

ChallengeStats challengeStats(List<SpeechAttempt> attempts, {int recentN = 5, DateTime? now}) {
  final today = now ?? DateTime.now();
  // 本周一 00:00（周一为一周之始）
  final weekStart = DateTime(today.year, today.month, today.day)
      .subtract(Duration(days: today.weekday - 1));
  final week = attempts.where((a) => !a.createdAt.isBefore(weekStart)).length;
  final overall = [for (final a in attempts) attemptOverallScore(a)];
  final totalSec = attempts.fold<int>(0, (s, a) => s + a.durationSec);
  final topics = attempts.map((a) => a.topicId).toSet();

  final scores = overall.whereType<double>().toList();
  final avg = scores.isEmpty
      ? null
      : scores.reduce((a, b) => a + b) / scores.length;

  final recent = overall.take(recentN).whereType<double>().toList();
  final older = overall.skip(recentN).whereType<double>().toList();
  double? delta;
  if (recent.isNotEmpty && older.isNotEmpty) {
    final ra = recent.reduce((a, b) => a + b) / recent.length;
    final oa = older.reduce((a, b) => a + b) / older.length;
    delta = ra - oa;
  }

  return ChallengeStats(
    totalAttempts: attempts.length,
    totalSec: totalSec,
    topicsTouched: topics.length,
    weekAttempts: week,
    avgScore: avg,
    recentDelta: delta,
  );
}
