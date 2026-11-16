import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:yanxu/data/materials.dart';
import 'package:yanxu/pages/reader_page.dart'
    show speedOfSlider, sliderOfSpeed, minSpeed, maxSpeed;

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
    expect(speedOfSlider(0), minSpeed);
    expect(speedOfSlider(1), maxSpeed);
    expect(speedOfSlider(0.5), closeTo(math.sqrt(minSpeed * maxSpeed), 0.01));
  });

  test('速度换算互逆：sliderOfSpeed(speedOfSlider(t)) ≈ t', () {
    for (var i = 0; i <= 10; i++) {
      final t = i / 10;
      final back = sliderOfSpeed(speedOfSlider(t));
      expect(back, closeTo(t, 0.001));
    }
  });

  test('最慢档 5px/s 一行 40px 文字约 8 秒，可读', () {
    expect(speedOfSlider(0), 5.0);
  });
}
