import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:yanxu/data/providers.dart';
import 'package:yanxu/pages/profile_page.dart';
import 'package:yanxu/services/ability_profile.dart';
import 'package:yanxu/services/review_result.dart';

/// 画像页（v0.10）：雷达六角渲染 + 明细行 + 空态（Q12/Q14/Q18）。
void main() {
  AbilityProfile fake(Map<String, double?> avg) => AbilityProfile(
        dims: {
          for (final d in kCapabilityDims)
            d: DimProfile(d, avg[d], avg[d] == null ? 0 : 3),
          for (final d in kObjectiveDims)
            d: DimProfile(d, avg[d], avg[d] == null ? 0 : 3),
        },
        hasData: avg.values.any((v) => v != null),
      );

  testWidgets('画像页：雷达与四角明细渲染，未测角标「暂未测量」', (tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(ProviderScope(
      overrides: [
        abilityProfileProvider.overrideWith((ref) async => fake({
              '结构清晰': 6.0, '内容深度': 7.2, '应变力': null, '感染力': 5.5,
              '吐字清晰': null, '表达流畅': 8.1,
            })),
      ],
      child: const MaterialApp(home: ProfilePage()),
    ));
    await tester.pumpAndSettle();

    expect(find.text('能力画像'), findsOneWidget);
    // 应变力 + 吐字清晰无样本 → 明细行「暂无评分」（雷达的「暂未测量」是画布字，不进 widget 树）
    expect(find.text('暂无评分'), findsNWidgets(2));
    expect(find.byWidgetPredicate((w) => w is CustomPaint), findsWidgets);
    expect(find.textContaining('7.2 分'), findsOneWidget);
    expect(find.textContaining('8.1 分'), findsOneWidget); // 表达流畅已点亮
  });

  testWidgets('画像页空态：引导先完成一次即兴（Q10）', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        abilityProfileProvider.overrideWith((ref) async => fake({})),
      ],
      child: const MaterialApp(home: ProfilePage()),
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('先完成一次即兴挑战'), findsOneWidget);
  });
}
