import 'package:flutter_test/flutter_test.dart';

import 'package:yanxu/data/db.dart';
import 'package:yanxu/data/materials.dart';
import 'package:yanxu/data/providers.dart';

Material2 _m(String id) => Material2(
    id: id, title: id, author: '', body: '', annotated: '', sentences: const []);

MaterialStat _stat(int clicks, DateTime last) =>
    MaterialStat(materialId: 'x', openCount: clicks, lastOpenedAt: last);

void main() {
  final t1 = DateTime(2026, 1, 1);
  final t2 = DateTime(2026, 1, 2);

  test('点击多的排前面', () {
    final stats = {
      'a': _stat(1, t1),
      'b': _stat(5, t1),
      'c': _stat(2, t1),
    };
    final all = ['a', 'b', 'c', 'd'].map(_m).toList();
    expect(sortByClicks(all, stats).map((m) => m.id).toList(),
        ['b', 'c', 'a', 'd']);
  });

  test('次数相同最近打开的在前', () {
    final stats = {'a': _stat(2, t1), 'b': _stat(2, t2)};
    final all = ['a', 'b'].map(_m).toList();
    expect(sortByClicks(all, stats).map((m) => m.id).toList(), ['b', 'a']);
  });

  test('没点过的保持素材原顺序，排在点过的后面', () {
    final stats = {'z': _stat(1, t1)};
    final all = ['x', 'y', 'z'].map(_m).toList();
    expect(sortByClicks(all, stats).map((m) => m.id).toList(), ['z', 'x', 'y']);
  });

  test('全部没点过 = 原顺序', () {
    final all = ['a', 'b', 'c'].map(_m).toList();
    expect(sortByClicks(all, {}).map((m) => m.id).toList(), ['a', 'b', 'c']);
  });
}
