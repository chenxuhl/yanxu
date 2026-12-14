import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:go_router/go_router.dart';

import 'package:yanxu/data/db.dart';
import 'package:yanxu/data/providers.dart';
import 'package:yanxu/data/topics.dart';
import 'package:yanxu/pages/topic_history_page.dart';
import 'package:yanxu/pages/topic_session_page.dart';
import 'package:yanxu/pages/topics_page.dart';
import 'package:yanxu/services/prescription.dart' show kDimFocus;
import 'package:yanxu/services/weakness_profile.dart';

/// 即兴挑战板块端到端冒烟：话题列表 → 会话页 → 历史页。不触录音/网络。
void main() {
  testWidgets('话题列表→会话页→历史页 贯通', (tester) async {
    final db = AppDb(NativeDatabase.memory());
    final container = ProviderContainer(overrides: [
      dbProvider.overrideWithValue(db),
      topicsProvider.overrideWith((ref) async {
        return const [
          Topic(
              id: 'cur-001',
              category: '时事观点',
              title: '你怎么看远程办公？',
              timeLimitSec: 180),
        ];
      }),
      weaknessProfileV2Provider.overrideWith((ref) async => null),
    ]);
    addTearDown(container.dispose);
    addTearDown(db.close);

    final router = GoRouter(
      initialLocation: '/topics',
      routes: [
      GoRoute(path: '/topics', builder: (_, __) => const TopicsPage()),
      GoRoute(
          path: '/topic-session/:id',
          builder: (_, s) =>
              TopicSessionPage(topicId: s.pathParameters['id']!)),
      GoRoute(
          path: '/topic-history/:id',
          builder: (_, s) =>
              TopicHistoryPage(topicId: s.pathParameters['id']!)),
    ]);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    // 1. 话题列表：标题与分类可见
    expect(find.text('你怎么看远程办公？'), findsOneWidget);
    expect(find.textContaining('时事观点'), findsWidgets);

    // 2. 点进会话页：题面分类 + 待机提示
    await tester.tap(find.text('你怎么看远程办公？'));
    await tester.pumpAndSettle();
    expect(find.text('时事观点'), findsOneWidget);
    expect(find.text('准备好就按下录音'), findsOneWidget);

    // 3. 会话页返回话题页（系统返回）
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    expect(find.text('你怎么看远程办公？'), findsOneWidget);

    // 4. 历史页空态（直达路由）
    final router2 = GoRouter(routes: [
      GoRoute(
          path: '/',
          builder: (_, __) =>
              const TopicHistoryPage(topicId: 'cur-001')),
    ]);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router2),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('还没有练习记录'), findsOneWidget);
  });

  testWidgets('会话页失败态：无 key 时给出引导', (tester) async {
    final db = AppDb(NativeDatabase.memory());
    final container = ProviderContainer(overrides: [
      dbProvider.overrideWithValue(db),
      topicsProvider.overrideWith((ref) async {
        return const [
          Topic(
              id: 'cur-002',
              category: '面试模拟',
              title: '请做一个自我介绍',
              timeLimitSec: 120),
        ];
      }),
      weaknessProfileV2Provider.overrideWith((ref) async => null),
    ]);
    addTearDown(container.dispose);
    addTearDown(db.close);

    final router = GoRouter(routes: [
      GoRoute(
          path: '/',
          builder: (_, __) =>
              const TopicSessionPage(topicId: 'cur-002')),
    ]);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('请做一个自我介绍'), findsOneWidget);
    expect(find.text('面试模拟'), findsOneWidget);
    expect(find.text('准备好就按下录音'), findsOneWidget);
  });

  testWidgets('v0.8.2 回归锁：AI 生成话题能点进会话页（不再「话题不存在」）',
      (tester) async {
    final db = AppDb(NativeDatabase.memory());
    // 造一道 AI 生成题入库（生成流水线写入路径同款）
    await db.addCustomTopic(CustomTopicsCompanion.insert(
      id: 'gen-时事观点-1',
      category: '时事观点',
      title: '你怎么看AI替代人类工作？',
      timeLimitSec: 180,
      createdAt: DateTime(2026, 12, 1, 10),
    ));
    final container = ProviderContainer(overrides: [
      dbProvider.overrideWithValue(db),
      topicsProvider.overrideWith((ref) async => const <Topic>[]),
      weaknessProfileV2Provider.overrideWith((ref) async => null),
    ]);
    addTearDown(container.dispose);
    addTearDown(db.close);

    final router = GoRouter(routes: [
      GoRoute(
          path: '/',
          builder: (_, __) =>
              const TopicSessionPage(topicId: 'gen-时事观点-1')),
    ]);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    // 修复前：会话页只查 assets 题库 → 「话题不存在」
    expect(find.text('话题不存在'), findsNothing);
    expect(find.text('你怎么看AI替代人类工作？'), findsOneWidget);
    expect(find.text('准备好就按下录音'), findsOneWidget);
  });

  testWidgets('练前准备单：模板 chips 平铺直选（④restyle，退役「点开看看」）',
      (tester) async {
    final db = AppDb(NativeDatabase.memory());
    final container = ProviderContainer(overrides: [
      dbProvider.overrideWithValue(db),
      topicsProvider.overrideWith((ref) async {
        return const [
          Topic(
              id: 'prep-1',
              category: '时事观点',
              title: '你怎么看远程办公？',
              timeLimitSec: 180),
        ];
      }),
      weaknessProfileV2Provider.overrideWith((ref) async => null),
    ]);
    addTearDown(container.dispose);
    addTearDown(db.close);

    final router = GoRouter(routes: [
      GoRoute(
          path: '/',
          builder: (_, __) => const TopicSessionPage(topicId: 'prep-1')),
    ]);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    // ④restyle 收编锁：题面/模板/动作区三层收编；chips 直选无需展开
    expect(find.text('练前目标 · 结构模板'), findsOneWidget);
    expect(find.byType(ChoiceChip), findsNWidgets(4));
    expect(find.text('点开看看'), findsNothing);
    expect(find.text('准备好就按下录音'), findsOneWidget);

    // 点 STAR → 目标行展示链路（评喂 prompt 前的 UI 源头）
    await tester.tap(find.text('STAR'));
    await tester.pump();
    expect(find.textContaining('STAR：'), findsOneWidget);
  });

  // ══ T3（#30 / ADR-0003）：处方短板带进「本次重点」 ══
  testWidgets('练前准备单：处方短板带进「本次重点」（④restyle 收编 → #30 改写）',
      (tester) async {
    final db = AppDb(NativeDatabase.memory());
    final container = ProviderContainer(overrides: [
      dbProvider.overrideWithValue(db),
      topicsProvider.overrideWith((ref) async {
        return const [
          Topic(
              id: 'prep-2',
              category: '职场表达',
              title: '如何推动跨部门协作？',
              timeLimitSec: 180,
              primaryDim: '内容深度'),
        ];
      }),
      weaknessProfileV2Provider.overrideWith((ref) async => null),
    ]);
    addTearDown(container.dispose);
    addTearDown(db.close);

    final router = GoRouter(routes: [
      GoRoute(
          path: '/',
          builder: (_, __) => const TopicSessionPage(
              topicId: 'prep-2', weaknessText: '观点缺乏具体事例支撑')),
    ]);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    // 旧路径（固定取 weaknesses.first）退役：本次重点改由处方带来的短板字段渲染
    expect(find.text('本次重点：观点缺乏具体事例支撑'), findsOneWidget);
  });

  testWidgets('自选题入口：路由未带 weaknessText → 按板块取 v2 短板第一条',
      (tester) async {
    final db = AppDb(NativeDatabase.memory());
    final container = ProviderContainer(overrides: [
      dbProvider.overrideWithValue(db),
      topicsProvider.overrideWith((ref) async {
        return const [
          Topic(
              id: 'prep-5',
              category: '职场表达',
              title: '如何推动跨部门协作？',
              timeLimitSec: 180,
              primaryDim: '内容深度'),
        ];
      }),
      weaknessProfileV2Provider.overrideWith((ref) async => const [
            WeaknessEntry(
                id: '结构清晰-1', dim: '结构清晰', text: '别的板块短板'),
            WeaknessEntry(
                id: '内容深度-1', dim: '内容深度', text: '观点缺乏具体事例支撑'),
            WeaknessEntry(
                id: '内容深度-2', dim: '内容深度', text: '该板块第二条不采用'),
          ]),
    ]);
    addTearDown(container.dispose);
    addTearDown(db.close);

    final router = GoRouter(routes: [
      GoRoute(
          path: '/',
          builder: (_, __) => const TopicSessionPage(topicId: 'prep-5')),
    ]);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('本次重点：观点缺乏具体事例支撑'), findsOneWidget);
    expect(find.textContaining('别的板块短板'), findsNothing);
    expect(find.textContaining('该板块第二条不采用'), findsNothing);
  });

  testWidgets('本次重点 v2 无短板（null）→ 回退板块通用文案（kDimFocus 兜底）',
      (tester) async {
    final db = AppDb(NativeDatabase.memory());
    final container = ProviderContainer(overrides: [
      dbProvider.overrideWithValue(db),
      topicsProvider.overrideWith((ref) async {
        return const [
          Topic(
              id: 'prep-3',
              category: '职场表达',
              title: '如何向上级汇报风险？',
              timeLimitSec: 180,
              primaryDim: '内容深度'),
        ];
      }),
      weaknessProfileV2Provider.overrideWith((ref) async => null),
    ]);
    addTearDown(container.dispose);
    addTearDown(db.close);

    final router = GoRouter(routes: [
      GoRoute(
          path: '/',
          builder: (_, __) => const TopicSessionPage(topicId: 'prep-3')),
    ]);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    expect(
        find.text('本次重点：${kDimFocus['内容深度']}'), findsOneWidget);
    expect(find.textContaining('短板'), findsNothing,
        reason: '无短板时不再渲染任何短板文案');
  });

  testWidgets('本次重点空态：无短板入参与无标签题 → 不渲染该行（不回归）',
      (tester) async {
    final db = AppDb(NativeDatabase.memory());
    final container = ProviderContainer(overrides: [
      dbProvider.overrideWithValue(db),
      topicsProvider.overrideWith((ref) async {
        return const [
          Topic(
              id: 'prep-4',
              category: '职场表达',
              title: '如何推动跨部门协作？',
              timeLimitSec: 180),
        ];
      }),
      weaknessProfileV2Provider.overrideWith((ref) async => null),
    ]);
    addTearDown(container.dispose);
    addTearDown(db.close);

    final router = GoRouter(routes: [
      GoRoute(
          path: '/',
          builder: (_, __) => const TopicSessionPage(topicId: 'prep-4')),
    ]);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('本次重点'), findsNothing);
    expect(find.text('准备好就按下录音'), findsOneWidget);
  });
}
