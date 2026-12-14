import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:yanxu/data/db.dart';
import 'package:yanxu/data/materials.dart';
import 'package:yanxu/data/providers.dart';
import 'package:yanxu/data/topics.dart';
import 'package:yanxu/pages/home_page.dart';
import 'package:yanxu/pages/profile_page.dart';
import 'package:yanxu/services/weakness_profile.dart';

/// 回归测试：首页瀑布流必须渲染出素材卡。
/// 背景：v0.2.4 卡片 Row(stretch) 在无界高度下 crash，整页白屏（所有文章消失）。
void main() {
  testWidgets('首页渲染素材卡片不崩溃', (tester) async {
    // 预置假 asset（首页从 materials.json 加载）
    const json = '''
{"version":1,"materials":[
 {"id":"t1","title":"测试篇","author":"张三","body":"第一句。第二句。",
  "annotated":"第一句。第二句。","sentences":["第一句。"],"category":"童话故事"}
]}''';
    final binding = TestWidgetsFlutterBinding.ensureInitialized();
    // 覆盖 asset 读取
    binding.defaultBinaryMessenger.setMockMessageHandler(
        'flutter/assets', (ByteData? message) async {
      final bytes = Uint8List.fromList(utf8.encode(json));
      return ByteData.view(bytes.buffer);
    });

    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: HomePage())),
    );
    await tester.pumpAndSettle();

    // 素材卡必须出现（此前 stretch bug 导致整页渲染失败）
    // 单篇素材同时出现在「今日推荐」和瀑布流，故断言 findsWidgets
    expect(find.text('测试篇'), findsWidgets);
  });

  testWidgets('画像进度卡零态：从未练过不亮卡', (tester) async {
    final db = AppDb(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(overrides: [
      dbProvider.overrideWithValue(db),
      fakeMaterials(),
      fakeTopics(),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: ProfilePage()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('连续练习'), findsNothing);
  });

  testWidgets('画像进度卡：练过一次三指标出现', (tester) async {
    final db = AppDb(NativeDatabase.memory());
    addTearDown(db.close);
    await db.addRecording('t1', 'x.m4a', 125);
    // 进度卡在画像页 data 分支内渲染：需一条可解析评审的 attempt 让画像非空态
    final aid = await db.addAttempt('t1', 'x.m4a', 125);
    await db.updateAttemptReview(
        aid, '{"scores": {"内容深度": 6}, "comments": {}, "suggestions": ["a"]}');
    final container = ProviderContainer(overrides: [
      dbProvider.overrideWithValue(db),
      fakeMaterials(),
      fakeTopics(),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: ProfilePage()),
      ),
    );
    await tester.pump();
    // ListView 懒构建：进度卡在列表尾，滚到才挂载（同短板卡测试）
    await tester.scrollUntilVisible(
      find.text('连续练习'),
      200,
      scrollable: find.byType(Scrollable).first,
    );

    expect(find.text('连续练习'), findsOneWidget);
    expect(find.text('1 天'), findsOneWidget);
    expect(find.text('累计 4 分钟'), findsOneWidget); // (125+125)/60 → 四舍五入 4
    expect(find.text('本周'), findsNothing); // 旧三指标文案已被周历圆点替代
  });

  testWidgets('排版轮回归：素材卡题两行放下、元信息行含作者', (tester) async {
    final db = AppDb(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(overrides: [
      dbProvider.overrideWithValue(db),
      fakeMaterials(),
      fakeTopics(),
      // T3 起处方链消费 v2 短板清单：真 provider 读 SharedPreferences，
      // 虚拟时钟下异步读永不落地 → pumpAndSettle 挂死（AGENTS.md 平台 mock 纪律）。
      // 空 db 语义 = 无清单，同 prescription_provider_test 的 null 用例。
      weaknessProfileV2Provider.overrideWith((ref) async => null),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: HomePage()),
      ),
    );
    await tester.pumpAndSettle();

    // 排版轮：卡题 maxLines 1→2（话题题中位 15 字，单行必截断）；
    // 分类·作者合并一行，旧的单行「张三」元信息不再存在
    final title = tester
        .widgetList<Text>(find.text('测试篇'))
        .first; // 今日推荐与瀑布流各一张卡，取第一张
    expect(title.maxLines, 2);
    expect(find.text('童话故事 · 张三'), findsOneWidget);
  });

  // ══ T3（#30 / ADR-0003）：短板经处方带进练前重点 ══
  // 链路锁：weaknessProfileV2Provider → prescribe → 处方卡「练前重点」。
  // 种一次内容深度评审让画像非空（最弱角=内容深度），override v2 清单。
  testWidgets('处方卡：短板带进练前重点（provider→prescribe 贯穿）',
      (tester) async {
    final db = AppDb(NativeDatabase.memory());
    addTearDown(db.close);
    final aid = await db.addAttempt('a1', 'x.m4a', 125);
    await db.updateAttemptReview(
        aid, '{"scores": {"内容深度": 5}, "comments": {}, "suggestions": ["a"]}');
    final container = ProviderContainer(overrides: [
      dbProvider.overrideWithValue(db),
      fakeMaterials(),
      topicsProvider.overrideWith((ref) async => const [
            Topic(
                id: 'a1',
                category: '时事观点',
                title: '你怎么看远程办公？',
                timeLimitSec: 180,
                primaryDim: '内容深度'),
          ]),
      weaknessProfileV2Provider.overrideWith((ref) async => const [
            WeaknessEntry(
                id: '内容深度-1',
                dim: '内容深度',
                text: '观点缺乏具体事例支撑，说了半天感受没有例子'),
          ]),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: HomePage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(
        find.text('练前重点：观点缺乏具体事例支撑，说了半天感受没有例子'),
        findsOneWidget);
  });
}

/// 素材/题库直接 override——asset mock 跨用例不稳（未应答的 channel
/// 消息会让处方卡 spinner 永动，pumpAndSettle 永不收尾）；
/// 进度卡只吃 db，素材题库内容与断言无关。
Override fakeTopics() => topicsProvider.overrideWith((ref) async => const [
      Topic(
          id: 'cur-001',
          category: '时事观点',
          title: '你怎么看远程办公？',
          timeLimitSec: 180),
    ]);

Override fakeMaterials() => materialsProvider.overrideWith((ref) async => [
      Material2(
          id: 't1',
          title: '测试篇',
          author: '张三',
          body: '第一句。第二句。',
          annotated: '第一句。第二句。',
          sentences: const ['第一句。'],
          category: '童话故事'),
    ]);
