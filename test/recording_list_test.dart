import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:drift/native.dart';

import 'package:yanxu/data/db.dart';
import 'package:yanxu/data/providers.dart';
import 'package:yanxu/data/recording_list.dart';

void main() {
  test('删除录音后列表 provider 自动刷新（v0.2.6 回归锁）', () async {
    // path_provider 的 MethodChannel 需要 binding + mock（host 测试无平台实现）
    TestWidgetsFlutterBinding.ensureInitialized();
    const tempDir = './.test_tmp';
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'),
            (call) async {
      return tempDir; // getApplicationDocumentsDirectory
    });
    final db = AppDb(NativeDatabase.memory());
    final container = ProviderContainer(
      overrides: [dbProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    addTearDown(db.close);

    await db.addRecording('m1', 'a.m4a', 30);
    await db.addRecording('m1', 'b.m4a', 40);

    // 初始列表两条
    expect((await container.read(allRecordingsProvider.future)).length, 2);

    // 通过控制器删除一条（非播放中——正是回归场景）
    final controller = container.read(recordingListProvider.notifier);
    final rows = await container.read(allRecordingsProvider.future);
    await controller.delete(db, rows.first);

    // provider 已失效：再次 read 触发重建，必须只剩 1 条
    expect((await container.read(allRecordingsProvider.future)).length, 1,
        reason: '删除非播放行后列表必须刷新');
    final family =
        await container.read(familyHistoryProvider('m1').future);
    expect(family.length, 1);
  });

  test('批量删除：逐条删除并刷新列表，全部 provider 同步', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    const tempDir = './.test_tmp';
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (call) async => tempDir);

    final db = AppDb(NativeDatabase.memory());
    final container = ProviderContainer(
      overrides: [dbProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    addTearDown(db.close);

    await db.addRecording('m1', 'a.m4a', 30);
    await db.addRecording('m1', 'b.m4a', 40);
    await db.addRecording('m2', 'c.m4a', 50);

    final rows = await container.read(allRecordingsProvider.future);
    expect(rows.length, 3);

    // 批量删 m1 的两条
    final controller = container.read(recordingListProvider.notifier);
    final batch = rows.where((r) => r.materialId == 'm1').toList();
    final (ok, fail) = await controller.deleteAll(db, batch);
    expect(ok, 2);
    expect(fail, 0);

    // 列表只剩 1 条，两个 family 同步
    final after = await container.read(allRecordingsProvider.future);
    expect(after.length, 1);
    expect(after.first.materialId, 'm2');
    expect(
        (await container.read(familyHistoryProvider('m1').future)).length, 0);
    expect(
        (await container.read(familyHistoryProvider('m2').future)).length, 1);
  });
}
