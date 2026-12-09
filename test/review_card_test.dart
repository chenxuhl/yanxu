import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:yanxu/services/siliconflow.dart';
import 'package:yanxu/widgets/review_card.dart';

/// v0.8.0 评审卡 UI：语速行 / 内联标注明细 / A2 涨跌行的出现条件。
void main() {
  ReviewResult review({List<ReviewHighlight> highlights = const []}) =>
      ReviewResult(
        scores: const {'内容深度': 6, '说服力': 7},
        comments: const {},
        suggestions: const ['举具体例子'],
        highlights: highlights,
      );

  Future<void> pump(WidgetTester tester, ReviewCard card) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: ListView(children: [card]))));
    await tester.pump();
  }

  testWidgets('有录音时长：语速行出现（200 字/60 秒）', (tester) async {
    await pump(
        tester,
        ReviewCard(
            review: review(),
            transcript: '今天' * 100, // 200 字
            durationSec: 60));
    expect(find.textContaining('语速 200 字/分'), findsOneWidget);
  });

  testWidgets('无录音时长：语速行不出现', (tester) async {
    await pump(tester,
        ReviewCard(review: review(), transcript: '今天' * 100));
    expect(find.textContaining('语速'), findsNothing);
  });

  testWidgets('标注：明细列出 note 与改写', (tester) async {
    await pump(
        tester,
        ReviewCard(
            review: review(highlights: [
              const ReviewHighlight(
                  quote: '今天很棒', type: 'good', note: '例证具体'),
              const ReviewHighlight(
                  quote: '没有例子', type: 'fix', note: '缺支撑', rewrite: '用数据说话'),
            ]),
            transcript: '今天很棒，但是没有例子。'));
    expect(find.textContaining('例证具体'), findsOneWidget);
    expect(find.textContaining('改写：用数据说话'), findsOneWidget);
  });

  testWidgets('previous null：无「vs 上次」；有 previous：均分对比一行', (tester) async {
    await pump(tester, ReviewCard(review: review()));
    expect(find.text('vs 上次'), findsNothing);

    await pump(
        tester,
        ReviewCard(
            review: review(),
            previous: const ReviewResult(
                scores: {'内容深度': 5, '说服力': 7},
                comments: {},
                suggestions: [])));
    expect(find.text('vs 上次'), findsOneWidget);
    // 降噪定案：均分对比一行（6.0 → 6.5，+0.5），不逐维列差
    expect(find.text('四维均分'), findsOneWidget);
    expect(find.text('6.0 → 6.5'), findsOneWidget);
    expect(find.text('+0.5'), findsOneWidget);
  });

  testWidgets('done 态卡全要素：均分行+语速行+建议+转写标注同屏', (tester) async {
    await pump(
        tester,
        ReviewCard(
            review: review(highlights: [
              const ReviewHighlight(
                  quote: '今天很棒', type: 'good', note: '例证具体'),
            ]),
            previous: const ReviewResult(
                scores: {'内容深度': 5, '说服力': 7},
                comments: {},
                suggestions: []),
            transcript: '今天' * 100, // 200 字
            durationSec: 60));
    expect(find.text('vs 上次'), findsOneWidget);
    expect(find.textContaining('语速 200 字/分'), findsOneWidget);
    expect(find.text('改进建议'), findsOneWidget);
    expect(find.text('你的阐述（转写）'), findsOneWidget);
    expect(find.textContaining('例证具体'), findsOneWidget);
  });

  testWidgets('Phase 1a：上次评审带 focus 时渲染「上次目标」行', (tester) async {
    final prev = parseReview(
        '{"scores": {"内容深度": 5}, "comments": {}, "suggestions": ["举例子"], '
        '"focus": {"problem": "观点缺事例", "evidence": "很多行业都这样", "nextGoal": "下次讲一个具体案例"}}');
    await pump(
        tester,
        ReviewCard(
            review: review(),
            previous: prev,
            transcript: '今天' * 100,
            durationSec: 60));
    expect(find.textContaining('上次目标：下次讲一个具体案例'), findsOneWidget);
  });
}
