import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';

import 'package:yanxu/data/db.dart';
import 'package:yanxu/data/providers.dart';
import 'package:yanxu/data/topics.dart';

/// allTopicsProvider：assets 题库 + AI 生成题的唯一合并源（v0.8.3 病修的底层）。
void main() {
  test('合并：生成题在前、assets 在后；id 全覆盖', () async {
    final db = AppDb(NativeDatabase.memory());
    addTearDown(db.close);
    await db.addCustomTopic(CustomTopicsCompanion.insert(
      id: 'gen-1',
      category: '时事观点',
      title: '生成题A',
      timeLimitSec: 180,
      createdAt: DateTime(2026, 12, 1, 10),
    ));
    await db.addCustomTopic(CustomTopicsCompanion.insert(
      id: 'gen-2',
      category: '面试模拟',
      title: '生成题B',
      timeLimitSec: 120,
      hint: const Value('STAR'),
      createdAt: DateTime(2026, 12, 1, 11),
    ));

    final container = ProviderContainer(overrides: [
      dbProvider.overrideWithValue(db),
      topicsProvider.overrideWith((ref) async => const [
            Topic(
                id: 'cur-1',
                category: '时事观点',
                title: '打包题',
                timeLimitSec: 180),
          ]),
    ]);
    addTearDown(container.dispose);

    final all = await container.read(allTopicsProvider.future);
    expect(all.map((t) => t.id), ['gen-2', 'gen-1', 'cur-1'],
        reason: '生成题按创建时间倒序在前');
    expect(all.firstWhere((t) => t.id == 'gen-2').hint, 'STAR',
        reason: '生成题 hint 带过');
  });

  test('无生成题时等于 assets 原列表', () async {
    final db = AppDb(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(overrides: [
      dbProvider.overrideWithValue(db),
      topicsProvider.overrideWith((ref) async => const [
            Topic(
                id: 'cur-1',
                category: '人生哲思',
                title: '打包题',
                timeLimitSec: 180),
          ]),
    ]);
    addTearDown(container.dispose);

    final all = await container.read(allTopicsProvider.future);
    expect(all.map((t) => t.id), ['cur-1']);
  });
}
