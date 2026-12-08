import 'db.dart';

/// 进度卡三指标（IDEAS ①轮）：连续练习天数 + 本周次数 + 累计开口分钟。
/// streak 口径 = 练习连续（跟读录音 + 即兴尝试）非打卡表；
/// 断签宽限不清零：缺 1 天不断签，连缺 2 天才断；今天没练不归零（活口）。
class PracticeProgress {
  /// 连续练习天数（含宽限：中间缺 1 天不清零）。
  final int streakDays;

  /// 本周练习次数（周一起，跟读 + 即兴合计）。
  final int weekCount;

  /// 累计开口秒数（跟读 + 即兴 durationSec 合计）。
  final int totalSec;

  /// 逐日开口秒数（dayKey yyyymmdd → 秒）——进度卡热力格（周历/月历）数据源。
  final Map<int, int> dailySec;

  const PracticeProgress({
    required this.streakDays,
    required this.weekCount,
    required this.totalSec,
    this.dailySec = const {},
  });

  /// 累计开口分钟（30 秒四舍五入记 1 分钟）。
  int get minutes => (totalSec / 60).round();

  /// 某日开口分钟（无记录为 0）；热力格深浅用。
  int minutesOf(int dayKey) => ((dailySec[dayKey] ?? 0) / 60).round();

  /// 某日是否有练习（周历圆点用）。
  bool practicedOn(int dayKey) => dailySec.containsKey(dayKey);
}

PracticeProgress practiceProgress({
  required List<Recording> recordings,
  required List<SpeechAttempt> attempts,
  DateTime? now,
}) {
  final today = now ?? DateTime.now();
  final days = <int>{};
  var totalSec = 0;
  final dailySec = <int, int>{};
  final weekStart = DateTime(today.year, today.month, today.day)
      .subtract(Duration(days: today.weekday - 1));
  var weekCount = 0;

  void accumulate(DateTime at, int sec) {
    final key = _dayKey(at);
    days.add(key);
    totalSec += sec;
    dailySec[key] = (dailySec[key] ?? 0) + sec;
    if (!at.isBefore(weekStart)) weekCount++;
  }

  for (final r in recordings) {
    accumulate(r.createdAt, r.durationSec);
  }
  for (final a in attempts) {
    accumulate(a.createdAt, a.durationSec);
  }

  return PracticeProgress(
    streakDays: _streak(days, today),
    weekCount: weekCount,
    totalSec: totalSec,
    dailySec: dailySec,
  );
}

int _dayKey(DateTime d) => d.year * 10000 + d.month * 100 + d.day;

/// dayKey 公开助手（yyyymmdd）：进度卡 UI 周历/热力格与 dailySec 同键。
int practiceDayKey(DateTime d) => _dayKey(d);

/// 连续练习天数：从今天（未练则从昨天，活口）往回走；
/// 沿途缺 1 天宽限跳过，连缺 2 天才断（不清零）。
int _streak(Set<int> days, DateTime today) {
  var cursor = DateTime(today.year, today.month, today.day);
  if (!days.contains(_dayKey(cursor))) {
    // 今天未练不归零：今天不算缺勤日，从昨天起算（仍享断签宽限）
    cursor = cursor.subtract(const Duration(days: 1));
  }
  var count = 0;
  while (true) {
    if (days.contains(_dayKey(cursor))) {
      count++;
      cursor = cursor.subtract(const Duration(days: 1));
    } else {
      // 断签宽限：跳过这 1 天，前一天也没练才断
      cursor = cursor.subtract(const Duration(days: 1));
      if (!days.contains(_dayKey(cursor))) break;
    }
  }
  return count;
}
