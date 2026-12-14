import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:yanxu/data/db.dart';
import 'package:yanxu/data/providers.dart';
import 'package:yanxu/services/siliconflow.dart';
import 'package:yanxu/services/weakness_profile.dart';

/// Q2 弱点画像数据层：建议收集 + provider 缓存逻辑（注入假 gen）。
void main() {
  SpeechAttempt attempt(int id, {String? review}) => SpeechAttempt(
        id: id,
        topicId: 't',
        filePath: 'f$id.m4a',
        createdAt: DateTime(2026, 12, 1, 10),
        durationSec: 60,
        transcript: null,
        review: review,
      );

  String reviewJson(List<String> suggestions) =>
      '{"scores": {"内容深度": 6}, "comments": {}, '
      '"suggestions": [${suggestions.map((s) => '"$s"').join(',')}]}' ;

  test('收集历次建议：全部解析，新在前（输入任意顺序）', () {
    final out = collectSuggestions([
      attempt(1, review: reviewJson(['旧建议A'])),
      attempt(2, review: reviewJson(['新建议B', '新建议C'])),
    ]);
    expect(out, ['新建议B', '新建议C', '旧建议A']);
  });

  test('坏 JSON 跳过不炸；无评审的 attempt 跳过', () {
    final out = collectSuggestions([
      attempt(3, review: '不是JSON'),
      attempt(2, review: reviewJson(['好的建议'])),
      attempt(1),
    ]);
    expect(out, ['好的建议']);
  });

  test('空列表返回空', () {
    expect(collectSuggestions(const []), isEmpty);
    expect(collectSuggestions([attempt(1)]), isEmpty);
  });

  group('parseWeaknessEntries：v2 聚类输出校验（拒收纪律对齐 parseReview）', () {
    const good = '{"weaknesses":['
        '{"id":"内容深度-1","dim":"内容深度","text":"观点缺乏事例支撑"},'
        '{"id":"结构清晰-2","dim":"结构清晰","text":"观点先后无条理"}]}';

    test('合法输出解析为 [{id,dim,text}]（含 ```json 围栏）', () {
      final out = parseWeaknessEntries('```json\n$good\n```');
      expect(out, [
        const WeaknessEntry(
            id: '内容深度-1', dim: '内容深度', text: '观点缺乏事例支撑'),
        const WeaknessEntry(
            id: '结构清晰-2', dim: '结构清晰', text: '观点先后无条理'),
      ]);
    });

    test('缺任一键 → 整体拒收', () {
      expect(
          () => parseWeaknessEntries(
              '{"weaknesses":[{"id":"内容深度-1","text":"缺 dim"}]}'),
          throwsFormatException);
      expect(
          () => parseWeaknessEntries(
              '{"weaknesses":[{"dim":"内容深度","text":"缺 id"}]}'),
          throwsFormatException);
      expect(
          () => parseWeaknessEntries(
              '{"weaknesses":[{"id":"内容深度-1","dim":"内容深度"}]}'),
          throwsFormatException);
    });

    test('dim 不在六角内 → 整体拒收', () {
      expect(
          () => parseWeaknessEntries(
              '{"weaknesses":[{"id":"领导力-1","dim":"领导力","text":"x"}]}'),
          throwsFormatException);
    });

    test('id 不符「板块-序号」或板块与 dim 不一致 → 整体拒收', () {
      // 无序号
      expect(
          () => parseWeaknessEntries(
              '{"weaknesses":[{"id":"内容深度","dim":"内容深度","text":"x"}]}'),
          throwsFormatException);
      // 三段
      expect(
          () => parseWeaknessEntries(
              '{"weaknesses":[{"id":"内容深度-1-2","dim":"内容深度","text":"x"}]}'),
          throwsFormatException);
      // id 的板块与 dim 不一致
      expect(
          () => parseWeaknessEntries(
              '{"weaknesses":[{"id":"结构清晰-1","dim":"内容深度","text":"x"}]}'),
          throwsFormatException);
      // 序号非正整数
      expect(
          () => parseWeaknessEntries(
              '{"weaknesses":[{"id":"内容深度-a","dim":"内容深度","text":"x"}]}'),
          throwsFormatException);
    });

    test('weaknesses 非列表 / 顶层非对象 / 条目非对象 → 拒收；空列表不拒', () {
      expect(() => parseWeaknessEntries('{"weaknesses": "x"}'),
          throwsFormatException);
      expect(() => parseWeaknessEntries('[{"id":"内容深度-1"}]'),
          throwsFormatException);
      expect(() => parseWeaknessEntries('{"weaknesses":["裸字符串"]}'),
          throwsFormatException);
      expect(parseWeaknessEntries('{"weaknesses":[]}'), isEmpty);
    });
  });

  group('v2 缓存编解码', () {
    test('roundtrip：条目 ↔ JSON 字符串列表（新键新格式）', () {
      const entries = [
        WeaknessEntry(id: '内容深度-1', dim: '内容深度', text: '观点缺乏事例支撑'),
      ];
      final encoded = encodeWeaknessCache(entries);
      expect(encoded, [
        '{"id":"内容深度-1","dim":"内容深度","text":"观点缺乏事例支撑"}'
      ]);
      expect(decodeWeaknessCache(encoded), entries);
    });

    test('坏缓存整体视为无缓存（启动读路径不炸）', () {
      expect(decodeWeaknessCache(['不是JSON']), isEmpty);
      expect(decodeWeaknessCache(['{"id":"内容深度-1"}']), isEmpty); // 缺键
      // 一条坏 → 整体空
      expect(
          decodeWeaknessCache([
            '{"id":"内容深度-1","dim":"内容深度","text":"x"}',
            '坏的第二条'
          ]),
          isEmpty);
      expect(decodeWeaknessCache(const []), isEmpty);
    });
  });

  group('buildWeaknessClusterPrompt：v2 上一版清单对照', () {
    const prev = [
      WeaknessEntry(id: '内容深度-1', dim: '内容深度', text: '观点缺乏事例支撑'),
      WeaknessEntry(id: '结构清晰-2', dim: '结构清晰', text: '观点先后无条理'),
    ];

    test('有上一版：清单 id 与文字进 prompt 作对照段', () {
      final p = buildWeaknessClusterPrompt(
        suggestions: const ['建议A', '建议B', '建议C'],
        previous: prev,
      );
      expect(p, contains('内容深度-1'));
      expect(p, contains('观点缺乏事例支撑'));
      expect(p, contains('结构清晰-2'));
      expect(p, contains('观点先后无条理'));
      expect(p, contains('【上一版短板清单】'));
    });

    test('首次（无上一版）：无对照段，建议照常进 prompt', () {
      final p =
          buildWeaknessClusterPrompt(suggestions: const ['建议A', '建议B', '建议C']);
      expect(p, isNot(contains('【上一版短板清单】')));
      expect(p, contains('建议A'));
    });

    test('六角板块与输出 schema（id/dim/text）圈定在 prompt 里', () {
      final p =
          buildWeaknessClusterPrompt(suggestions: const ['建议A', '建议B', '建议C']);
      for (final d in kRadarDims) {
        expect(p, contains(d));
      }
      expect(p, contains('"id"'));
      expect(p, contains('"dim"'));
      expect(p, contains('"text"'));
    });
  });

  group('weaknessProfileProvider 缓存逻辑（注入假 gen）', () {
    Future<ProviderContainer> harness({
      required int reviewedCount,
      Map<String, Object> prefsSeed = const {},
      required Future<List<String>> Function(List<String>) gen,
    }) async {
      SharedPreferences.setMockInitialValues(prefsSeed.cast<String, Object>());
      final db = AppDb(NativeDatabase.memory());
      for (var i = 1; i <= reviewedCount; i++) {
        await db.addAttempt('t', 'f$i.m4a', 60);
        await db.updateAttemptReview(i, reviewJson(['建议$i']));
      }
      final container = ProviderContainer(overrides: [
        dbProvider.overrideWithValue(db),
        weaknessGenProvider.overrideWithValue(gen),
      ]);
      return container;
    }

    test('≥3 次评审：聚类落库并写戳', () async {
      var genCalls = 0;
      final container = await harness(
        reviewedCount: 3,
        gen: (s) async {
          genCalls++;
          return const ['共性短板A', '共性短板B'];
        },
      );
      addTearDown(container.dispose);
      final w = await container.read(weaknessProfileProvider.future);
      expect(w, ['共性短板A', '共性短板B']);
      expect(genCalls, 1);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList(kWeaknessKey), ['共性短板A', '共性短板B']);
      expect(prefs.getInt(kWeaknessCountKey), 3);
    });

    test('评审数没变：缓存命中，gen 不再调用', () async {
      var genCalls = 0;
      final container = await harness(
        reviewedCount: 3,
        prefsSeed: {
          kWeaknessKey: <String>['旧画像'],
          kWeaknessCountKey: 3,
        },
        gen: (s) async {
          genCalls++;
          return const ['新画像'];
        },
      );
      addTearDown(container.dispose);
      final w = await container.read(weaknessProfileProvider.future);
      expect(w, ['旧画像']);
      expect(genCalls, 0);
    });

    test('<3 次评审且无缓存 → null，gen 不调用', () async {
      var genCalls = 0;
      final container = await harness(
        reviewedCount: 2,
        gen: (s) async {
          genCalls++;
          return const ['x'];
        },
      );
      addTearDown(container.dispose);
      expect(await container.read(weaknessProfileProvider.future), isNull);
      expect(genCalls, 0);
    });

    test('聚类失败：有旧画像用旧，无旧为 null', () async {
      final container = await harness(
        reviewedCount: 5,
        prefsSeed: {
          kWeaknessKey: <String>['旧画像'],
          kWeaknessCountKey: 4, // 戳不匹配 → 触发重算 → 失败降级
        },
        gen: (s) async => throw Exception('LLM 挂了'),
      );
      addTearDown(container.dispose);
      expect(await container.read(weaknessProfileProvider.future), ['旧画像']);

      final container2 = await harness(
        reviewedCount: 5,
        gen: (s) async => throw Exception('LLM 挂了'),
      );
      addTearDown(container2.dispose);
      expect(await container2.read(weaknessProfileProvider.future), isNull);
    });
  });
}
