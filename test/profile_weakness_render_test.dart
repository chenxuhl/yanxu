import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:yanxu/data/db.dart';
import 'package:yanxu/data/providers.dart';
import 'package:yanxu/pages/profile_page.dart';

/// 短板卡渲染回归锁：prefs 注入画像缓存（v2 结构化条目串）+ 5 条评审种库，
/// ProfilePage 应渲染「你的短板」卡（懒构建：scrollUntilVisible）。
/// v1 键已被 v2 丢弃策略取代（工票 #28），本锁改种 v2 键。
void main() {
  testWidgets('注入 prefs + 种库后 ProfilePage 渲染短板卡', (tester) async {
    SharedPreferences.setMockInitialValues({
      'flutter.weakness_profile_v2': <String>[
        '{"id":"内容深度-1","dim":"内容深度","text":"观点缺乏具体事例支撑，说了半天感受没有例子"}',
        '{"id":"表达流畅-1","dim":"表达流畅","text":"转折词单一，全篇只有然后"}',
        '{"id":"内容深度-2","dim":"内容深度","text":"例子不够具体，缺时间人物细节"}',
      ],
      'flutter.weakness_profile_v2_attempt_count': 5,
    });
    final db = AppDb(NativeDatabase.memory());
    addTearDown(db.close);
    final reviews = List.generate(
      5,
      (i) =>
          '{"scores": {"内容深度": ${4 + i % 3}, "结构清晰": 6, "应变力": 5, "感染力": 5}, "comments": {}, "suggestions": ["建议$i"]}',
    );
    for (var i = 0; i < reviews.length; i++) {
      final id = await db.addAttempt('cur-001', 's$i.m4a', 120);
      await db.updateAttemptReview(id, reviews[i]);
    }
    final container = ProviderContainer(overrides: [
      dbProvider.overrideWithValue(db),
      topicsProvider.overrideWith((ref) async => const []),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: ProfilePage()),
      ),
    );
    await tester.pumpAndSettle();

    // ListView 懒构建：滚到才挂载，直滚动至短板卡出现
    await tester.scrollUntilVisible(
      find.text('你的短板'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('你的短板'), findsOneWidget);
    expect(find.textContaining('观点缺乏具体事例支撑'), findsOneWidget);
  });
}
