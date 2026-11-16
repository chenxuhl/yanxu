import 'package:flutter_test/flutter_test.dart';

import 'package:yanxu/data/materials.dart';

void main() {
  test('dailyPick 同一天稳定', () {
    final m = Material2(
        id: 'a',
        title: 't',
        author: 'x',
        body: 'b',
        annotated: 'b',
        sentences: const []);
    final all = List.generate(3, (i) => m);
    final d = DateTime(2026, 11, 16);
    expect(dailyPick(all, d).id, dailyPick(all, d).id);
  });
}
