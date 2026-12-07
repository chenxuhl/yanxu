import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:yanxu/widgets/app_icons.dart';
import 'package:drift/native.dart';

import 'package:yanxu/data/db.dart';
import 'package:yanxu/data/materials.dart';
import 'package:yanxu/data/providers.dart';
import 'package:yanxu/pages/reader_page.dart';

/// 复现测试：点录音后「录音中 Ns」的秒数是否随时间跳动。
/// 历史：v0.2.5~v0.2.8 三次修复未根治。真根因：短篇素材内容不足一屏时
/// maxScrollExtent==0，_onTick 每帧误判「到底」置 _reachedEnd，
/// 状态文本被「已读到底部」抢占，录音时长永不显示。
/// 秒数驱动用 clockProvider 假钟（pump 虚拟时间不推进真实 DateTime.now）。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('短篇素材录音：状态显示录音中且秒数前进', (tester) async {
    final db = AppDb(NativeDatabase.memory());
    // 可控假钟：pump 的虚拟时间不推进真实 DateTime.now，秒数由假钟驱动
    var fakeNow = DateTime(2026, 11, 17, 12, 0, 0);
    final container = ProviderContainer(overrides: [
      dbProvider.overrideWithValue(db),
      clockProvider.overrideWithValue(() => fakeNow),
      materialsProvider.overrideWith((ref) async {
        return [
          Material2(
              id: 't1',
              title: '测试篇',
              author: '张三',
              body: '第一句。第二句。',
              annotated: '第一句。第二句。',
              sentences: const []),
        ];
      }),
    ]);
    addTearDown(container.dispose);
    addTearDown(db.close);

    // path_provider mock
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (call) async => '/tmp');
    // record mock：权限通过，start/pause/resume/stop 都成功
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('com.llfbandit.record/messages'), (call) async {
      switch (call.method) {
        case 'hasPermission':
          return true;
        case 'start':
          return true;
        case 'pause':
        case 'resume':
        case 'dispose':
          return null;
        case 'stop':
          return '/tmp/fake.m4a';
        default:
          return null;
      }
    });

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: ReaderPage(materialId: 't1')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('准备就绪'), findsOneWidget);

    // 点录音钮。录音启动后 _ticker.repeat() 永不 settle，只能定长 pump
    await tester.tap(appIcon(AppIcons.mic));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    // 诊断断言 1：录音已启动（结束圆钮出现）
    expect(appIcon(AppIcons.stop), findsOneWidget,
        reason: '点击录音后应出现「结束」圆钮');

    // 诊断断言 2：状态文本切到「录音中」（此前被「已读到底部」抢占 = 真根因）
    expect(find.textContaining('录音中'), findsOneWidget,
        reason: '短篇素材（内容不足一屏）也必须显示录音状态');

    // 推进假钟 2 秒 → pump 两帧 → 秒数必须前进
    fakeNow = fakeNow.add(const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    final text = tester.widget<Text>(find.textContaining('录音中')).data!;
    final sec = int.parse(RegExp(r'(\d+)s').firstMatch(text)!.group(1)!);
    expect(sec, greaterThanOrEqualTo(2),
        reason: '假钟推进 2s 后录音时长必须 ≥2（回归锁：恒 0 不跳动）');
  });
}

/// AppIcon 无 IconData 可用 byIcon——按 IconDef 身份找。
Finder appIcon(IconDef def) =>
    find.byWidgetPredicate((w) => w is AppIcon && identical(w.def, def));
