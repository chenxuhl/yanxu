import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:yanxu/data/db.dart';
import 'package:yanxu/data/providers.dart';
import 'package:yanxu/services/siliconflow.dart';
import 'package:yanxu/services/weakness_profile.dart';

/// Q2 弱点画像数据层：建议收集 + v2 短板契约（解析校验/缓存编解码/prompt）
/// + provider 缓存逻辑（注入假 gen，不花 API）。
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

  group('weaknessProfileV2Provider 缓存逻辑（注入假 gen）', () {
    Future<ProviderContainer> harness({
      required int reviewedCount,
      Map<String, Object> prefsSeed = const {},
      required Future<List<WeaknessEntry>> Function(
          List<String>, List<WeaknessEntry>) gen,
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

    test('≥3 次评审：聚类落库（v2 键、JSON 条目串）并写戳；旧出口出文字列表', () async {
      var genCalls = 0;
      final genPrev = <List<WeaknessEntry>>[];
      final container = await harness(
        reviewedCount: 3,
        gen: (s, previous) async {
          genCalls++;
          genPrev.add(previous);
          return const [
            WeaknessEntry(id: '内容深度-1', dim: '内容深度', text: '观点缺乏事例支撑'),
            WeaknessEntry(id: '结构清晰-1', dim: '结构清晰', text: '观点先后无条理'),
          ];
        },
      );
      addTearDown(container.dispose);
      final w = await container.read(weaknessProfileV2Provider.future);
      expect(w, const [
        WeaknessEntry(id: '内容深度-1', dim: '内容深度', text: '观点缺乏事例支撑'),
        WeaknessEntry(id: '结构清晰-1', dim: '结构清晰', text: '观点先后无条理'),
      ]);
      expect(genCalls, 1);
      expect(genPrev.single, isEmpty); // 首次无缓存 → gen 对照入参为空
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList(kWeaknessKey), [
        '{"id":"内容深度-1","dim":"内容深度","text":"观点缺乏事例支撑"}',
        '{"id":"结构清晰-1","dim":"结构清晰","text":"观点先后无条理"}',
      ]);
      expect(prefs.getInt(kWeaknessCountKey), 3);
      // 旧出口（消费者 T2/T3 迁移前的兼容面）：条目 → 文字列表
      expect(await container.read(weaknessProfileProvider.future),
          ['观点缺乏事例支撑', '观点先后无条理']);
    });

    test('评审数没变：v2 缓存命中，gen 不再调用', () async {
      var genCalls = 0;
      final container = await harness(
        reviewedCount: 3,
        prefsSeed: {
          kWeaknessKey: <String>[
            '{"id":"内容深度-1","dim":"内容深度","text":"旧短板"}'
          ],
          kWeaknessCountKey: 3,
        },
        gen: (s, previous) async {
          genCalls++;
          return const [
            WeaknessEntry(id: '内容深度-2', dim: '内容深度', text: '新短板')
          ];
        },
      );
      addTearDown(container.dispose);
      final w = await container.read(weaknessProfileV2Provider.future);
      expect(w,
          const [WeaknessEntry(id: '内容深度-1', dim: '内容深度', text: '旧短板')]);
      expect(genCalls, 0);
    });

    test('<3 次评审且无缓存 → null，gen 不调用', () async {
      var genCalls = 0;
      final container = await harness(
        reviewedCount: 2,
        gen: (s, previous) async {
          genCalls++;
          return const [WeaknessEntry(id: '内容深度-1', dim: '内容深度', text: 'x')];
        },
      );
      addTearDown(container.dispose);
      expect(await container.read(weaknessProfileV2Provider.future), isNull);
      expect(genCalls, 0);
    });

    test('聚类失败/空：有旧用旧、没有就无（回退语义不变）', () async {
      final failed = await harness(
        reviewedCount: 5,
        prefsSeed: {
          kWeaknessKey: <String>[
            '{"id":"内容深度-1","dim":"内容深度","text":"旧短板"}'
          ],
          kWeaknessCountKey: 4, // 戳不匹配 → 触发重算 → 失败降级
        },
        gen: (s, previous) async => throw Exception('LLM 挂了'),
      );
      addTearDown(failed.dispose);
      expect(await failed.read(weaknessProfileV2Provider.future),
          const [WeaknessEntry(id: '内容深度-1', dim: '内容深度', text: '旧短板')]);

      final failedNoCache = await harness(
        reviewedCount: 5,
        gen: (s, previous) async => throw Exception('LLM 挂了'),
      );
      addTearDown(failedNoCache.dispose);
      expect(await failedNoCache.read(weaknessProfileV2Provider.future), isNull);

      final emptyGen = await harness(
        reviewedCount: 5,
        prefsSeed: {
          kWeaknessKey: <String>[
            '{"id":"内容深度-1","dim":"内容深度","text":"旧短板"}'
          ],
          kWeaknessCountKey: 4,
        },
        gen: (s, previous) async => const [],
      );
      addTearDown(emptyGen.dispose);
      expect(await emptyGen.read(weaknessProfileV2Provider.future),
          const [WeaknessEntry(id: '内容深度-1', dim: '内容深度', text: '旧短板')]);
    });

    test('缓存未命中：gen 收到上一版清单作对照输入', () async {
      final genPrev = <List<WeaknessEntry>>[];
      final container = await harness(
        reviewedCount: 5,
        prefsSeed: {
          kWeaknessKey: <String>[
            '{"id":"内容深度-1","dim":"内容深度","text":"旧短板"}'
          ],
          kWeaknessCountKey: 4, // 戳不匹配 → 重算，但旧清单仍作对照
        },
        gen: (s, previous) async {
          genPrev.add(previous);
          return const [
            WeaknessEntry(id: '内容深度-1', dim: '内容深度', text: '旧短板微调')
          ];
        },
      );
      addTearDown(container.dispose);
      await container.read(weaknessProfileV2Provider.future);
      expect(
          genPrev.single,
          const [WeaknessEntry(id: '内容深度-1', dim: '内容深度', text: '旧短板')]);
    });

    test('启动遇 v1 键：整体丢弃，按无缓存处理（不阻塞）', () async {
      var genCalls = 0;
      final container = await harness(
        reviewedCount: 2, // 不足 3 不能聚类——丢弃后也不能拿 v1 顶上
        prefsSeed: {
          'weakness_profile_v1': <String>['旧画像A', '旧画像B'],
          'weakness_profile_attempt_count': 99,
        },
        gen: (s, previous) async {
          genCalls++;
          return const [WeaknessEntry(id: '内容深度-1', dim: '内容深度', text: 'x')];
        },
      );
      addTearDown(container.dispose);
      expect(await container.read(weaknessProfileV2Provider.future), isNull);
      expect(genCalls, 0);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey('weakness_profile_v1'), isFalse);
      expect(prefs.containsKey('weakness_profile_attempt_count'), isFalse);
    });

    test('v1 旧数据不进对照输入：达标后按无缓存重建', () async {
      final genPrev = <List<WeaknessEntry>>[];
      final container = await harness(
        reviewedCount: 3,
        prefsSeed: {
          'weakness_profile_v1': <String>['旧画像A'],
          'weakness_profile_attempt_count': 99,
        },
        gen: (s, previous) async {
          genPrev.add(previous);
          return const [WeaknessEntry(id: '内容深度-1', dim: '内容深度', text: '新短板')];
        },
      );
      addTearDown(container.dispose);
      final w = await container.read(weaknessProfileV2Provider.future);
      expect(
          w, const [WeaknessEntry(id: '内容深度-1', dim: '内容深度', text: '新短板')]);
      expect(genPrev.single, isEmpty); // v1 不迁移 → 对照入参为空
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey('weakness_profile_v1'), isFalse);
    });

    test('坏 v2 缓存：视为无缓存，达标即重建', () async {
      final container = await harness(
        reviewedCount: 3,
        prefsSeed: {
          kWeaknessKey: <String>['不是JSON'],
          kWeaknessCountKey: 3, // 即使戳匹配，坏缓存也不命中
        },
        gen: (s, previous) async => const [
          WeaknessEntry(id: '内容深度-1', dim: '内容深度', text: '重建短板')
        ],
      );
      addTearDown(container.dispose);
      final w = await container.read(weaknessProfileV2Provider.future);
      expect(w,
          const [WeaknessEntry(id: '内容深度-1', dim: '内容深度', text: '重建短板')]);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList(kWeaknessKey), [
        '{"id":"内容深度-1","dim":"内容深度","text":"重建短板"}'
      ]);
    });
  });
}
