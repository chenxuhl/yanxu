import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:yanxu/widgets/app_icons.dart';
import 'package:drift/native.dart';

import 'package:yanxu/data/db.dart';
import 'package:yanxu/data/providers.dart';
import 'package:yanxu/data/topics.dart';
import 'package:yanxu/pages/topic_session_page.dart';
import 'package:go_router/go_router.dart';

/// 即兴录音时长核算回归：假钟推进 45s（中途暂停 5s 不计时），
/// 结束后 attempts 表 durationSec 必须 = 40±。防御时长双计/漏计。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('即兴录音时长：45s 中含 5s 暂停，入库 40s', (tester) async {
    var fakeNow = DateTime(2026, 11, 18, 20, 0, 0);
    final db = AppDb(NativeDatabase.memory());
    final container = ProviderContainer(overrides: [
      dbProvider.overrideWithValue(db),
      clockProvider.overrideWithValue(() => fakeNow),
      ampSamplingProvider.overrideWithValue(false), // 振幅 Timer 会挂死 pumpAndSettle
      topicsProvider.overrideWith((ref) async {
        return const [
          Topic(
              id: 'cur-001',
              category: '时事观点',
              title: '时长测试题',
              timeLimitSec: 300),
        ];
      }),
      weaknessProfileV2Provider.overrideWith((ref) async => null),
    ]);
    addTearDown(container.dispose);
    addTearDown(db.close);

    // record / path_provider 的平台通道 mock
    Future<Object?>? handler(MethodCall call) async {
      switch (call.method) {
        case 'start':
          return true;
        case 'hasPermission':
          return true;
        case 'stop':
          return '/tmp/fake.m4a';
        default:
          return null;
      }
    }

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('com.llfbandit.record/messages'),
            handler);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (call) async => './.test_tmp');

    final router = GoRouter(routes: [
      GoRoute(
          path: '/',
          builder: (_, __) =>
              const TopicSessionPage(topicId: 'cur-001')),
    ]);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    // 开始录音
    await tester.tap(appIcon(AppIcons.mic));
    await tester.pump(const Duration(milliseconds: 200));
    expect(appIcon(AppIcons.stop), findsOneWidget, reason: '进入录音态');

    // 前进 20s
    fakeNow = fakeNow.add(const Duration(seconds: 20));
    await tester.pump(const Duration(seconds: 1));

    // 暂停 5s（墙钟在走但不计时）——点 IconButton 的 pause 图标（文本不可点）
    await tester.tap(appIcon(AppIcons.pause));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    // 中间断言：是否真的进入暂停态
    expect(find.textContaining('已暂停'), findsOneWidget,
        reason: '点暂停后必须进入暂停态（未进入说明状态机断链）');
    fakeNow = fakeNow.add(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 1));

    // 继续录 20s（暂停态图标是 play_arrow，点 IconButton）
    await tester.tap(appIcon(AppIcons.play));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    fakeNow = fakeNow.add(const Duration(seconds: 20));
    await tester.pump(const Duration(seconds: 1));

    // 结束（40s ≥ 30 → 入库）
    await tester.tap(appIcon(AppIcons.stop));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }

    final rows = await db.attemptsOf('cur-001');
    expect(rows, isNotEmpty, reason: '40s 录音必须入库');
    expect(rows.first.durationSec, 40,
        reason: '20+20 计 40s，暂停 5s 不计（时长双计/漏计回归锁）');
  });

  testWidgets('倒计时归零自动停止并入库（UI 承诺「到点自动保存评审」）', (tester) async {
    var fakeNow = DateTime(2026, 11, 18, 21, 0, 0);
    final db = AppDb(NativeDatabase.memory());
    final container = ProviderContainer(overrides: [
      dbProvider.overrideWithValue(db),
      clockProvider.overrideWithValue(() => fakeNow),
      ampSamplingProvider.overrideWithValue(false),
      topicsProvider.overrideWith((ref) async {
        return const [
          Topic(
              id: 'cur-001',
              category: '时事观点',
              title: '超时测试题',
              timeLimitSec: 60), // 1 分钟限时
        ];
      }),
      weaknessProfileV2Provider.overrideWith((ref) async => null),
    ]);
    addTearDown(container.dispose);
    addTearDown(db.close);

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('com.llfbandit.record/messages'),
            (call) async {
      switch (call.method) {
        case 'start':
          return true;
        case 'hasPermission':
          return true;
        case 'stop':
          return '/tmp/fake.m4a';
        default:
          return null;
      }
    });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (call) async => './.test_tmp');

    final router = GoRouter(routes: [
      GoRoute(
          path: '/',
          builder: (_, __) =>
              const TopicSessionPage(topicId: 'cur-001')),
    ]);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(appIcon(AppIcons.mic));
    await tester.pump(const Duration(milliseconds: 300));
    expect(appIcon(AppIcons.stop), findsOneWidget);

    // 假钟推进到 61 秒（每次 pump 让 1s timer 走一拍）
    for (var i = 0; i < 62; i++) {
      fakeNow = fakeNow.add(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
    }
    // 到点必须触发自动停止：不再有结束按钮，且已入库
    expect(appIcon(AppIcons.stop), findsNothing,
        reason: '倒计时归零必须自动停止（此前录音无限继续）');
    final rows = await db.attemptsOf('cur-001');
    expect(rows, isNotEmpty, reason: '到点自动停止后必须入库');
    expect(rows.first.durationSec, greaterThanOrEqualTo(55),
        reason: '到点时长 ≈ 60s');
  });
}

/// AppIcon 无 IconData 可用 byIcon——按 IconDef 身份找。
Finder appIcon(IconDef def) =>
    find.byWidgetPredicate((w) => w is AppIcon && identical(w.def, def));
