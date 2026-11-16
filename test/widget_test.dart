import 'package:flutter_test/flutter_test.dart';

import 'package:yanxu/data/materials.dart';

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

  test('dailyPick 相邻两天会轮换（60 篇下不同天不同篇概率受模运算保证）', () {
    final all = List.generate(60, (i) => _m('m$i'));
    // 11-16 和 11-17 的 dayKey 差 1，模 60 必不同
    final a = dailyPick(all, DateTime(2026, 11, 16));
    final b = dailyPick(all, DateTime(2026, 11, 17));
    expect(a.id == b.id, false);
  });
}
