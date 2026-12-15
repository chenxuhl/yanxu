import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:yanxu/data/db.dart';
import 'package:yanxu/data/providers.dart';
import 'package:yanxu/data/topics.dart';
import 'package:yanxu/pages/profile_page.dart';
import 'package:yanxu/services/weakness_profile.dart';
import 'package:yanxu/widgets/app_colors.dart';
import 'package:yanxu/widgets/app_icons.dart';

/// 短板卡渲染回归锁（T4，#31）：prefs 注入画像缓存（v2 结构化条目串）+
/// 种库后，ProfilePage 渲染「你的短板」卡（懒构建：scrollUntilVisible）；
/// 状态行三态——在好转（事实文案）/ 已改善（绿卡 + 打勾）/ 不足 3 次
/// 评审（无状态行）。widget 测试纪律（AGENTS 平台 mock 段）：读
/// SharedPreferences 的 provider 一律 override（新用例）或 prefs mock
/// （首例锁真实 prefs→v2 路径），题库直接 override，不碰 asset mock。
void main() {
  // ── 种库助手 ──
  String reviewOf({List<String>? hits}) => jsonEncode({
        'scores': const {'内容深度': 6, '结构清晰': 6, '应变力': 5, '感染力': 5},
        'comments': const {},
        'suggestions': const ['建议'],
        if (hits != null) 'weaknessHits': hits,
      });

  Future<void> seedAttempt(AppDb db, String topicId, String review) async {
    final id = await db.addAttempt(topicId, 's.m4a', 120);
    await db.updateAttemptReview(id, review);
  }

  const t1 = Topic(
      id: 't1',
      category: '时事观点',
      title: '你怎么看远程办公？',
      timeLimitSec: 180,
      primaryDim: '内容深度');

  Finder checkIcon() => find.byWidgetPredicate(
      (w) => w is AppIcon && identical(w.def, AppIcons.checkCircle));

  /// 短板卡容器装饰（左 3px 色条是短板卡签名；周历圆点/热力格边框宽度不同）
  List<BoxDecoration> weakCardDecorations(WidgetTester tester) {
    final out = <BoxDecoration>[];
    for (final c in tester.widgetList<Container>(find.byType(Container))) {
      final d = c.decoration;
      if (d is! BoxDecoration) continue;
      final b = d.border;
      if (b is Border && b.left.width == 3) out.add(d);
    }
    return out;
  }

  Future<void> pumpProfile(WidgetTester tester, ProviderContainer container) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: ProfilePage()),
      ),
    );
    await tester.pumpAndSettle();
  }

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

    await pumpProfile(tester, container);

    // ListView 懒构建：滚到才挂载，直滚动至短板卡出现
    await tester.scrollUntilVisible(
      find.text('你的短板'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('你的短板'), findsOneWidget);
    expect(find.textContaining('观点缺乏具体事例支撑'), findsOneWidget);
    // cur-001 无板块归属（topics 空表）→ 评审序列为空 → 无状态行、无打勾
    expect(find.textContaining('没再出现'), findsNothing);
    expect(checkIcon(), findsNothing);
  });

  testWidgets('短板在好转：状态行渲染事实文案（卡保持警示色）', (tester) async {
    final db = AppDb(NativeDatabase.memory());
    addTearDown(db.close);
    // 3 次内容深度评审（种库即插入序，id 1→3 旧→新）：
    // 最新一次又出现，较早两次没出现 → 2 次没出现 = 在好转
    await seedAttempt(db, 't1', reviewOf(hits: []));
    await seedAttempt(db, 't1', reviewOf(hits: []));
    await seedAttempt(db, 't1', reviewOf(hits: ['内容深度-1']));
    final container = ProviderContainer(overrides: [
      dbProvider.overrideWithValue(db),
      topicsProvider.overrideWith((ref) async => const [t1]),
      weaknessProfileV2Provider.overrideWith((ref) async => const [
            WeaknessEntry(
                id: '内容深度-1',
                dim: '内容深度',
                text: '观点缺乏具体事例支撑'),
          ]),
    ]);
    addTearDown(container.dispose);

    await pumpProfile(tester, container);
    await tester.scrollUntilVisible(
      find.text('最近 3 次里 2 次没再出现'),
      200,
      scrollable: find.byType(Scrollable).first,
    );

    expect(find.text('最近 3 次里 2 次没再出现'), findsOneWidget);
    expect(checkIcon(), findsNothing); // 打勾是已改善态专属
    final decorations = weakCardDecorations(tester);
    expect(decorations, hasLength(1));
    expect(decorations.single.color, AppPalette.light.warn.withValues(alpha: 0.1));
    expect(
        (decorations.single.border as Border).left.color, AppPalette.light.warn);
  });

  testWidgets('短板已改善：卡变绿 + 打勾 + 文案（旧评审混合不误判）', (tester) async {
    final db = AppDb(NativeDatabase.memory());
    addTearDown(db.close);
    // 窗口 = 最近 3 次（新→旧）：v4 空数组 ×2 + 旧评审（无 weaknessHits 键，
    // 规格定案按「当场未标记 = 未出现」计）→ 3 次没出现 = 已改善
    await seedAttempt(db, 't1', reviewOf()); // 最旧：v3 旧评审
    await seedAttempt(db, 't1', reviewOf(hits: []));
    await seedAttempt(db, 't1', reviewOf(hits: []));
    final container = ProviderContainer(overrides: [
      dbProvider.overrideWithValue(db),
      topicsProvider.overrideWith((ref) async => const [t1]),
      weaknessProfileV2Provider.overrideWith((ref) async => const [
            WeaknessEntry(
                id: '内容深度-1',
                dim: '内容深度',
                text: '观点缺乏具体事例支撑'),
          ]),
    ]);
    addTearDown(container.dispose);

    await pumpProfile(tester, container);
    await tester.scrollUntilVisible(
      find.text('最近 3 次都没再出现，已改善'),
      200,
      scrollable: find.byType(Scrollable).first,
    );

    expect(find.text('最近 3 次都没再出现，已改善'), findsOneWidget);
    expect(checkIcon(), findsOneWidget);
    final decorations = weakCardDecorations(tester);
    expect(decorations, hasLength(1));
    expect(decorations.single.color, AppPalette.light.good.withValues(alpha: 0.1));
    expect(
        (decorations.single.border as Border).left.color, AppPalette.light.good);
  });

  testWidgets('不足 3 次评审：不渲染状态行（数据不足不显示误导信号）', (tester) async {
    final db = AppDb(NativeDatabase.memory());
    addTearDown(db.close);
    // 只有 2 次评审（都没出现）→ 不足窗口 → null，卡照常渲染无状态行
    await seedAttempt(db, 't1', reviewOf(hits: []));
    await seedAttempt(db, 't1', reviewOf(hits: []));
    final container = ProviderContainer(overrides: [
      dbProvider.overrideWithValue(db),
      topicsProvider.overrideWith((ref) async => const [t1]),
      weaknessProfileV2Provider.overrideWith((ref) async => const [
            WeaknessEntry(
                id: '内容深度-1',
                dim: '内容深度',
                text: '观点缺乏具体事例支撑'),
          ]),
    ]);
    addTearDown(container.dispose);

    await pumpProfile(tester, container);
    // 滚到短板文字本身（卡已挂载，负断言才有效——懒构建下未挂载≠不存在）
    await tester.scrollUntilVisible(
      find.textContaining('观点缺乏具体事例支撑'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('观点缺乏具体事例支撑'), findsOneWidget);
    expect(find.textContaining('没再出现'), findsNothing);
    expect(checkIcon(), findsNothing);
  });

  testWidgets('质量趋势卡：够格维度出结论，样本不足不亮卡', (tester) async {
    final db = AppDb(NativeDatabase.memory());
    addTearDown(db.close);
    // 新→旧插入：更早 5 条 5 分 + 最新 5 条 9 分 → 近5均分 9.0，前5均分 5.0
    // （种库 id 递增 = 插入序即旧→新，allAttempts 倒序出）
    for (var i = 0; i < 5; i++) {
      final id = await db.addAttempt('cur-001', 's$i.m4a', 120);
      await db.updateAttemptReview(
          id, '{"scores":{"内容深度":5},"comments":{},"suggestions":[]}');
    }
    for (var i = 0; i < 5; i++) {
      final id = await db.addAttempt('cur-001', 'n$i.m4a', 120);
      await db.updateAttemptReview(
          id, '{"scores":{"内容深度":9},"comments":{},"suggestions":[]}');
    }
    final container = ProviderContainer(overrides: [
      dbProvider.overrideWithValue(db),
      topicsProvider.overrideWith((ref) async => const []),
    ]);
    addTearDown(container.dispose);

    await pumpProfile(tester, container);

    await tester.scrollUntilVisible(
      find.text('质量趋势'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('质量趋势'), findsOneWidget);
    expect(find.textContaining('近5次均分 9.0'), findsOneWidget);
    expect(find.textContaining('+4.0'), findsOneWidget);
  });
}
