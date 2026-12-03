import 'dart:convert';

/// 流畅度测量（GLOSSARY Q20，2026-12-03 定案）：
/// 录音期间的振幅采样 → 停顿统计 → 0-10 综合分。
/// 纯函数，无插件依赖——采样由 UI 层从 record 的 onAmplitudeChanged 收集。
///
/// 证据基础（2026-12-03 检索）：听感流畅与停顿频率相关性最强（r≈0.6），
/// 停顿时长次之（r≈0.46）（Suzuki, Kormos & Uchihara 2021）；
/// 停顿阈值对独白语音 200ms 最优（Gao, Sun & Li 2025）。
/// 权重：停顿频率 0.55 + 最长停顿 0.45。
/// 锚点为工程约定（近似标定），真机采样后可调：
///   停顿率：≤3 次/分=10 分，≥20 次/分=0 分，线性内插
///   最长停顿：≤800ms=10 分，≥4000ms=0 分，线性内插
class FluencyStats {
  final int pauseCount; // ≥pauseThresholdMs 的静音段数
  final int longestPauseMs;
  final int speechSec; // 去除停顿后的发声秒数（粗略）
  final int totalSec;
  final double fluency; // 0-10

  const FluencyStats({
    required this.pauseCount,
    required this.longestPauseMs,
    required this.speechSec,
    required this.totalSec,
    required this.fluency,
  });

  Map<String, dynamic> toJson() => {
        'pauseCount': pauseCount,
        'longestPauseMs': longestPauseMs,
        'speechSec': speechSec,
        'totalSec': totalSec,
        'fluency': fluency,
      };

  /// 存 speech_attempts.metrics 的 JSON；解析失败返回 null（坏数据不炸画像）。
  static FluencyStats? parse(String? raw) {
    if (raw == null) return null;
    try {
      final d = jsonDecode(raw);
      if (d is! Map<String, dynamic>) return null;
      return FluencyStats(
        pauseCount: (d['pauseCount'] as num?)?.toInt() ?? 0,
        longestPauseMs: (d['longestPauseMs'] as num?)?.toInt() ?? 0,
        speechSec: (d['speechSec'] as num?)?.toInt() ?? 0,
        totalSec: (d['totalSec'] as num?)?.toInt() ?? 0,
        fluency: (d['fluency'] as num?)?.toDouble() ?? 0,
      );
    } catch (_) {
      return null;
    }
  }
}

/// [dbSamples] 录音期间按固定间隔的振幅（dBFS，静音≈-100..-45，发声≈-30..0）。
/// 采样中断（如暂停期）传 null 占位——占位算停顿候选但不计入最长停顿超限。
FluencyStats fluencyFromAmplitude(
  List<double?> dbSamples, {
  int intervalMs = 100,
  double silenceDb = -45,
  int pauseThresholdMs = 200,
}) {
  if (dbSamples.isEmpty) {
    return const FluencyStats(
        pauseCount: 0, longestPauseMs: 0, speechSec: 0, totalSec: 0, fluency: 0);
  }
  var pauseCount = 0;
  var longestMs = 0;
  var currentSilentMs = 0;
  var silentTotalMs = 0;
  // 连续静音段累计；跨过阈值即计一次停顿
  for (final s in dbSamples) {
    final silent = s == null || s < silenceDb;
    if (silent) {
      currentSilentMs += intervalMs;
    } else {
      if (currentSilentMs >= pauseThresholdMs) {
        pauseCount++;
        if (currentSilentMs > longestMs) longestMs = currentSilentMs;
      }
      silentTotalMs += currentSilentMs;
      currentSilentMs = 0;
    }
  }
  // 尾部静音段
  if (currentSilentMs >= pauseThresholdMs) {
    pauseCount++;
    if (currentSilentMs > longestMs) longestMs = currentSilentMs;
  }
  silentTotalMs += currentSilentMs;

  final totalMs = dbSamples.length * intervalMs;
  final totalSec = (totalMs / 1000).round();
  final speechSec = ((totalMs - silentTotalMs) / 1000).round();
  final minutes = totalMs / 60000;
  final pauseRate = minutes > 0 ? pauseCount / minutes : 0.0;

  double lerp(double v, double lo, double hi) =>
      ((v - lo) / (hi - lo)).clamp(0.0, 1.0);
  final pauseScore = 10 * lerp(pauseRate, 20, 3); // 3/min→10, 20/min→0
  final longestScore = 10 * lerp(longestMs.toDouble(), 4000, 800);
  final fluency = (pauseScore * 0.55 + longestScore * 0.45);

  return FluencyStats(
    pauseCount: pauseCount,
    longestPauseMs: longestMs,
    speechSec: speechSec,
    totalSec: totalSec,
    fluency: double.parse(fluency.toStringAsFixed(1)),
  );
}
