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

  testWidgets('previous null：无「vs 上次」；有 previous：出现且显示 +1', (tester) async {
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
    expect(find.text('+1'), findsOneWidget); // 内容深度 6−5
    expect(find.text('持平'), findsOneWidget); // 说服力 7−7
  });
}
