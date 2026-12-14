import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:go_router/go_router.dart';

import 'package:yanxu/data/db.dart';
import 'package:yanxu/data/providers.dart';
import 'package:yanxu/data/topics.dart';
import 'package:yanxu/pages/rehearsal_page.dart';
import 'package:yanxu/pages/topic_session_page.dart';
import 'package:yanxu/services/siliconflow.dart';
import 'package:yanxu/services/weakness_profile.dart';

/// 真实排练（GLOSSARY）：入口页 + 听众三问 prompt + 短板聚类排除。
void main() {
  test('排练 prompt：听众三问两轴，不混入教练六轴/画像/练前目标', () {
    final p = buildReviewPrompt(
      title: '明天向主管申请项目延期',
      category: kRehearsalCategory,
      transcript: '我想申请延期',
      weaknesses: const [
        WeaknessEntry(id: '内容深度-1', dim: '内容深度', text: '观点缺乏具体事例支撑'),
      ],
      goal: 'PREP',
    );
    expect(p, contains('听众三问'));
    expect(p, contains('主张明确'));
    expect(p, contains('行动清晰'));
    expect(p, contains('【场合】明天向主管申请项目延期'));
    // 训练语义不进真实任务：六轴教练/画像短板/结构模板（T2 回归锁：v4 短板段也不进）
    expect(p.contains('表达教练'), isFalse);
    expect(p.contains('【用户短板清单】'), isFalse);
    expect(p.contains('weaknessHits'), isFalse);
    expect(p.contains('【练前目标】'), isFalse);
    // 同场合重练：上次反馈跟踪保留
    final again = buildReviewPrompt(
      title: 'x',
      category: kRehearsalCategory,
      transcript: 'x',
      previous: parseReview(
          '{"scores": {"主张明确": 5, "行动清晰": 4}, "comments": {}, "suggestions": ["延到哪天没说"]}'),
    );
    expect(again, contains('【上次排练同一场合】'));
    expect(again, contains('延到哪天没说'));
  });

  test('短板聚类排除真实排练建议（任务特定，非共性短板）', () {
    SpeechAttempt attempt(int id, String topicId, String review) =>
        SpeechAttempt(
          id: id,
          topicId: topicId,
          filePath: 'f$id.m4a',
          createdAt: DateTime(2026, 12, 1, 10),
          durationSec: 60,
          transcript: null,
          review: review,
        );
    String reviewJson(List<String> suggestions) =>
        '{"scores": {"内容深度": 6}, "comments": {}, '
        '"suggestions": [${suggestions.map((s) => '"$s"').join(',')}]}';
    final out = collectSuggestions([
      attempt(1, 'cur-1', reviewJson(['训练共性短板'])),
      attempt(2, 'real-1730000000000', reviewJson(['延到哪天没说'])),
    ]);
    expect(out, ['训练共性短板']);
  });

  testWidgets('排练入口：录场合 → 建题 → 进会话页（听众三问构图）', (tester) async {
    final db = AppDb(NativeDatabase.memory());
    final container = ProviderContainer(overrides: [
      dbProvider.overrideWithValue(db),
      topicsProvider.overrideWith((ref) async => const <Topic>[]),
      ampSamplingProvider.overrideWithValue(false),
      weaknessProfileV2Provider.overrideWith((ref) async => null),
    ]);
    addTearDown(container.dispose);
    addTearDown(db.close);

    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, __) => const RehearsalPage()),
      GoRoute(
        path: '/topic-session/:id',
        builder: (_, s) =>
            TopicSessionPage(topicId: s.pathParameters['id']!),
      ),
    ]);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
        find.byType(TextField), '明天向主管申请项目延期');
    await tester.tap(find.text('开始排练'));
    await tester.pumpAndSettle();

    // 会话页：排练构图（听众三问替代模板 chips）+ 排练 AppBar + 动作区不变
    expect(find.text('明天向主管申请项目延期'), findsOneWidget);
    expect(find.text('真实排练'), findsWidgets); // AppBar + 分类标签
    expect(find.text('听众最想听到'), findsOneWidget);
    expect(find.text('练前目标 · 结构模板'), findsNothing);
    expect(find.text('准备好就按下录音'), findsOneWidget);

    // 同场合复用同题：返回再排练一次，custom_topics 仍只有一行
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byType(TextField), '明天向主管申请项目延期');
    await tester.tap(find.text('开始排练'));
    await tester.pumpAndSettle();
    final customs = await db.allCustomTopics();
    expect(customs.length, 1);
    expect(customs.first.id, startsWith(kRehearsalIdPrefix));
    expect(customs.first.category, kRehearsalCategory);
  });
}
