import 'package:flutter_test/flutter_test.dart';

import 'package:yanxu/services/fluency_meter.dart';

/// 流畅度测量（GLOSSARY Q20）：振幅采样 → 停顿统计 → 0-10。
/// 证据锚点：停顿阈值 200ms（Gao 2025）；权重 停顿率 0.55 + 最长停顿 0.45。
void main() {
  List<double?> speech(int n) => List.filled(n, -20.0); // 持续发声

  test('持续发声无停顿 → 满分', () {
    final s = fluencyFromAmplitude(speech(300)); // 30 秒
    expect(s.pauseCount, 0);
    expect(s.longestPauseMs, 0);
    expect(s.speechSec, 30);
    expect(s.fluency, 10.0);
  });

  test('200ms 以下短静音不算停顿（阈值 Gao 2025）', () {
    // 199ms 静音夹在发声中：不计停顿
    final s = fluencyFromAmplitude([...speech(10), ...List.filled(1, -60.0), ...speech(10)],
        intervalMs: 100, pauseThresholdMs: 200);
    expect(s.pauseCount, 0, reason: '100ms < 200ms 阈值');
  });

  test('一次 1 秒停顿：计 1 次，扣分有限', () {
    final s = fluencyFromAmplitude(
        [...speech(100), ...List.filled(10, -60.0), ...speech(190)]); // 30s
    expect(s.pauseCount, 1);
    expect(s.longestPauseMs, 1000);
    expect(s.fluency, inInclusiveRange(9.0, 10.0));
  });

  test('密集停顿 + 长停顿 → 低分', () {
    final samples = <double?>[];
    for (var i = 0; i < 10; i++) {
      samples.addAll(speech(5)); // 0.5s
      samples.addAll(List.filled(40, -60.0)); // 4s 停顿
    }
    final s = fluencyFromAmplitude(samples); // 45s：13.3 次/分、最长 4s
    expect(s.pauseCount, 10);
    expect(s.fluency, lessThan(3.0));
  });

  test('空采样与全静音不炸', () {
    expect(fluencyFromAmplitude(const []).fluency, 0.0);
    final allSilent = fluencyFromAmplitude(List.filled(100, -80.0));
    expect(allSilent.totalSec, 10);
    expect(allSilent.speechSec, 0);
  });

  test('JSON 互逆；坏串 parse 返回 null（坏数据不炸画像）', () {
    final s = fluencyFromAmplitude(
        [...speech(50), ...List.filled(30, -60.0), ...speech(20)]);
    final back = FluencyStats.parse(
        '{"pauseCount":${s.pauseCount},"longestPauseMs":${s.longestPauseMs},'
        '"speechSec":${s.speechSec},"totalSec":${s.totalSec},"fluency":${s.fluency}}');
    expect(back!.pauseCount, s.pauseCount);
    expect(back.fluency, s.fluency);
    expect(FluencyStats.parse('{broken'), isNull);
    expect(FluencyStats.parse(null), isNull);
  });
}
