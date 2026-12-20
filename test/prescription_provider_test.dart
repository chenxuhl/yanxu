import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';

import 'package:yanxu/data/db.dart';
import 'package:yanxu/data/materials.dart';
import 'package:yanxu/data/providers.dart';
import 'package:yanxu/data/topics.dart';
import 'package:yanxu/services/weakness_profile.dart';

/// T3（#30 / ADR-0003）provider 接线锁：weaknessProfileV2Provider 的
/// v2 结构化清单必须传进 prescribe——处方卡/会话页的练前重点个性化由此而来。
/// 纯 provider 测试（无 widget）：种一次内容深度评审让画像最弱角=内容深度。
/// prescriptionProvider（首页处方卡）与 nextPrescriptionProvider（done 态
/// 「接下来」卡）两条链都锁：v2 清单随行、短板按选中板块带进字段。
void main() {
  Future<ProviderContainer> seeded({
    List<WeaknessEntry>? weaknesses,
  }) async {
    final db = AppDb(NativeDatabase.memory());
    addTearDown(db.close);
    final aid = await db.addAttempt('a1', 'x.m4a', 125);
    await db.updateAttemptReview(aid,
        '{"scores": {"内容深度": 5}, "comments": {}, "suggestions": ["a"]}');
    final container = ProviderContainer(overrides: [
      dbProvider.overrideWithValue(db),
      topicsProvider.overrideWith((ref) async => const [
            Topic(
                id: 'a1',
                category: '时事观点',
                title: '你怎么看远程办公？',
                timeLimitSec: 180,
                primaryDim: '内容深度'),
          ]),
      materialsProvider.overrideWith((ref) async => const []),
      weaknessProfileV2Provider.overrideWith((ref) async => weaknesses),
    ]);
    addTearDown(container.dispose);
    return container;
  }

  test('prescriptionProvider：v2 清单传进 prescribe，短板带进字段', () async {
    final container = await seeded(weaknesses: const [
      WeaknessEntry(
          id: '内容深度-1', dim: '内容深度', text: '观点缺乏具体事例支撑'),
    ]);
    final rx = await container.read(prescriptionProvider.future);
    expect(rx.dim, '内容深度');
    expect(rx.weaknessText, '观点缺乏具体事例支撑');
  });

  test('nextPrescriptionProvider：done 态「接下来」链同样带短板（排除刚练的题）',
      () async {
    final db = AppDb(NativeDatabase.memory());
    addTearDown(db.close);
    final aid = await db.addAttempt('a1', 'x.m4a', 125);
    await db.updateAttemptReview(aid,
        '{"scores": {"内容深度": 5}, "comments": {}, "suggestions": ["a"]}');
    final container = ProviderContainer(overrides: [
      dbProvider.overrideWithValue(db),
      topicsProvider.overrideWith((ref) async => const [
            Topic(id: 'a1', category: '时事观点', title: '刚练完的题', timeLimitSec: 180, primaryDim: '内容深度'),
            Topic(id: 'a2', category: '时事观点', title: '接下来的题', timeLimitSec: 180, primaryDim: '内容深度'),
          ]),
      materialsProvider.overrideWith((ref) async => const []),
      weaknessProfileV2Provider.overrideWith((ref) async => const [
            WeaknessEntry(
                id: '内容深度-1', dim: '内容深度', text: '观点缺乏具体事例支撑'),
          ]),
    ]);
    addTearDown(container.dispose);
    final rx = await container.read(nextPrescriptionProvider('a1').future);
    expect(rx.topic!.id, 'a2', reason: '排除刚练的题，选题规则不回归');
    expect(rx.weaknessText, '观点缺乏具体事例支撑',
        reason: 'v2 清单随行：接下来卡的练前重点同样个性化');
  });

  test('prescriptionProvider：v2 为 null（无清单）→ 处方照常，短板字段空',
      () async {
    final container = await seeded(weaknesses: null);
    final rx = await container.read(prescriptionProvider.future);
    expect(rx.dim, '内容深度');
    expect(rx.weaknessText, isNull);
  });

  test('prescriptionForDimProvider：指定板块直达（画像页「练这个」不再直读 db）',
      () async {
    final container = await seeded(weaknesses: const [
      WeaknessEntry(id: '内容深度-1', dim: '内容深度', text: '观点缺乏具体事例支撑'),
    ]);
    final rx = await container.read(prescriptionForDimProvider('内容深度').future);
    expect(rx.dim, '内容深度', reason: 'forceDim 生效');
    expect(rx.topic!.id, 'a1');
    expect(rx.weaknessText, '观点缺乏具体事例支撑',
        reason: 'v2 清单随行，指定板块的短板带进练前重点');
  });
}
