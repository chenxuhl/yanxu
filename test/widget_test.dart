import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:yanxu/data/materials.dart';
import 'package:yanxu/data/recording_session.dart' show recordingFileName;
import 'package:yanxu/pages/reader_page.dart'
    show
        linesPerMinOfSlider,
        sliderOfLinesPerMin,
        pxPerSecOf,
        minLinesPerMin,
        maxLinesPerMin,
        normalLinesPerMin,
        minRecordingSec;

Material2 _m(String id) => Material2(
    id: id,
    title: 't',
    author: 'a',
    body: 'b',
    annotated: 'b',
    sentences: const []);

void main() {
  test('dailyPick 同一天稳定返回同一篇', () {
    final all = [_m('m0'), _m('m1')];
    final d = DateTime(2026, 11, 16);
    expect(dailyPick(all, d).id, dailyPick(all, d).id);
  });

  test('dailyPick 结果始终在素材范围内', () {
    final all = List.generate(7, (i) => _m('m$i'));
    for (var day = 1; day <= 30; day++) {
      final pick =
          dailyPick(all, DateTime(2026, 11, day)).id;
      expect(all.map((m) => m.id), contains(pick));
    }
  });

  test('速度换算：两端对齐，中点为几何均值', () {
    expect(linesPerMinOfSlider(0), minLinesPerMin);
    expect(linesPerMinOfSlider(1), maxLinesPerMin);
    expect(linesPerMinOfSlider(0.5),
        closeTo(math.sqrt(minLinesPerMin * maxLinesPerMin), 0.01));
  });

  test('速度换算互逆：sliderOfLinesPerMin(linesPerMinOfSlider(t)) ≈ t', () {
    for (var i = 0; i <= 10; i++) {
      final t = i / 10;
      final back = sliderOfLinesPerMin(linesPerMinOfSlider(t));
      expect(back, closeTo(t, 0.001));
    }
  });

  test('正常读速锚点：15行/分 ≈ 240字/分（每行16字）', () {
    // 正常朗读 240 字/分，一行约 16 字 → 15 行/分
    expect(normalLinesPerMin, 15.0);
    // 字号 22 时 px/s = 15/60 * 22 * 2 = 11px/s
    expect(pxPerSecOf(normalLinesPerMin, 22), closeTo(11.0, 0.01));
  });

  test('字号放大时像素速度等比放大，读速恒定', () {
    final p22 = pxPerSecOf(15, 22);
    final p32 = pxPerSecOf(15, 32);
    // 字号 22→32，px/s 也按 22→32 比例放大 → 同样文字量/秒
    expect(p32 / p22, closeTo(32 / 22, 0.001));
  });

  test('最慢档 6行/分 = 0.4x 读速，慢速练习可用', () {
    expect(minLinesPerMin / normalLinesPerMin, closeTo(0.4, 0.01));
  });

  test('录音文件名：标题安全化（import 真实现，不再重复 regex）', () {
    expect(
        recordingFileName('滕王阁序', DateTime(2026, 11, 17, 15, 30, 12)),
        '滕王阁序_20261117_153012.m4a');
    expect(recordingFileName('再别 康桥', DateTime(2026, 1, 1)),
        '再别_康桥_20260101_000000.m4a');
  });

  test('≥10 秒入库/打卡的产品规则常量', () {
    expect(minRecordingSec, 10);
  });
}
