import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'db.dart';
import 'materials.dart';
import 'paths.dart' show resolveRecordingPath;
import 'practice_progress.dart';
import 'topics.dart';
import '../services/attempt_pipeline.dart';
import '../services/ability_profile.dart';
import '../services/prescription.dart';
import '../services/review_result.dart' show ReviewResult;
import '../services/siliconflow.dart';
import '../services/weakness_profile.dart';
import 'weakness_status.dart';

/// 真实排练题 id 集合（GLOSSARY「真实排练」）：任务特定反馈不进画像——
/// 评分轴（主张明确/行动清晰）与六轴不同，混入会污染板块均分；
/// 排除方式同实测题（assessmentTopicIds）。
Future<Set<String>> rehearsalTopicIdsOf(List<Topic> all) async => {
      for (final t in all) if (t.category == kRehearsalCategory) t.id,
    };

final dbProvider = Provider<AppDb>((ref) {
  final db = AppDb();
  ref.onDispose(db.close);
  return db;
});

/// 主题模式（深色模式轮延伸）：设置页三选一（跟随系统/浅色/深色），
/// main() 预载 SharedPreferences 后 overrideWithInitialValue，切换即生效并持久化。
const kThemeModePref = 'theme_mode';
final themeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.system);

ThemeMode themeModeOf(String? raw) {
  switch (raw) {
    case 'light':
      return ThemeMode.light;
    case 'dark':
      return ThemeMode.dark;
    default:
      return ThemeMode.system;
  }
}

String themeModeRaw(ThemeMode m) =>
    m == ThemeMode.light ? 'light' : (m == ThemeMode.dark ? 'dark' : 'system');

/// 时钟注入点：生产=系统墙钟；测试=可控假钟（验证录音秒数前进）。
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// 话题题库（AssetBundle 只读，一次加载）。
final topicsProvider = FutureProvider<List<Topic>>((ref) async {
  final raw = await rootBundle.loadString('assets/topics.json');
  return parseTopics(raw);
});

/// 用户生成话题（db custom_topics 表，生成按钮写入，删除后 invalidate）。
final customTopicsProvider =
    FutureProvider<List<CustomTopic>>((ref) async {
  return ref.watch(dbProvider).allCustomTopics();
});

/// 全量话题 = assets 题库 + 用户生成（生成在前）。
/// 会话/历史/录音库按 id 查找话题的唯一来源——v0.8.2 前 AI 生成题点不进
/// 的根因：列表页合并展示、会话页却只查 assets。
final allTopicsProvider = FutureProvider<List<Topic>>((ref) async {
  final base = await ref.watch(topicsProvider.future);
  final customs = await ref.watch(customTopicsProvider.future);
  return [
    for (final c in customs)
      Topic(
        id: c.id,
        category: c.category,
        title: c.title,
        timeLimitSec: c.timeLimitSec,
        hint: c.hint,
      ),
    ...base,
  ];
});

/// 按 id 找话题（候选5）：UI watch 用；异步回调里用 topics.dart 的 findTopic(all, id)。
final topicByIdProvider = FutureProvider.autoDispose.family<Topic?, String>(
    (ref, id) async => findTopic(await ref.watch(allTopicsProvider.future), id));

/// 评审管线（候选5）：构造（key 解析/路径拼回）集中一处，调用方只拿成品。
/// key 在此异步预取进闭包——run/runFollowup 内部同步取，不再各页手搓。
final attemptPipelineProvider = FutureProvider<AttemptPipeline>((ref) async {
  final key = await siliconflowKey();
  return AttemptPipeline(
    db: ref.watch(dbProvider),
    apiKey: () => key ?? '',
    resolveAudioPath: resolveRecordingPath,
  );
});

/// 各话题尝试次数（topicId → 次数），列表页「已练 N 次」角标。
/// 从 dbAttemptsProvider 派生（候选2：随失效点级联，不再单独失效）。
final attemptCountsProvider = FutureProvider<Map<String, int>>((ref) async {
  final counts = <String, int>{};
  for (final a in await ref.watch(dbAttemptsProvider.future)) {
    counts[a.topicId] = (counts[a.topicId] ?? 0) + 1;
  }
  return counts;
});

/// ══ 落库事实的两个唯一失效点（候选2，ADR-0001 搭车轮）══
/// 派生 provider（画像/短板/进度/计数/各列表）全部 watch 它们；
/// 回填/删除后调用点只 invalidate 这两个，契约进依赖链而非注释+人工巡检。
final dbAttemptsProvider =
    FutureProvider<List<SpeechAttempt>>((ref) => ref.watch(dbProvider).allAttempts());
final dbRecordingsProvider =
    FutureProvider<List<Recording>>((ref) => ref.watch(dbProvider).allRecordings());

/// 进度卡三指标（GLOSSARY 进度卡）：首页/挑战录音库共用。
/// 每次练习、删除录音或挑战记录后只 invalidate 两个 db provider（级联到这）。
final practiceProgressProvider = FutureProvider<PracticeProgress>((ref) async {
  return practiceProgress(
    recordings: await ref.watch(dbRecordingsProvider.future),
    attempts: await ref.watch(dbAttemptsProvider.future),
  );
});

/// 质量趋势（画像页短板卡上方一句话，v0.18 grilling 定案）：
/// 每维近 5 次 vs 前 5 次滑动均分；与画像同口径（实测题 + 真实排练不参与），
/// 随唯一失效点 dbAttemptsProvider 级联。
final qualityTrendProvider = FutureProvider<List<QualityTrend>>((ref) async {
  return qualityTrend(
    await ref.watch(dbAttemptsProvider.future),
    excludedTopicIds: {
      ...await ref.watch(assessmentTopicIdsProvider.future),
      ...await rehearsalTopicIdsOf(await ref.watch(allTopicsProvider.future)),
    },
  );
});

/// 素材点击统计（materialId → 统计行），首页排序用。
final materialStatsProvider =
    FutureProvider<Map<String, MaterialStat>>((ref) async {
  return ref.watch(dbProvider).allMaterialStats();
});

/// 各素材录音条数（materialId → 条数），首页卡片角标用。
/// 各素材录音条数（materialId → 条数），首页卡片角标用。
/// 从 dbRecordingsProvider 派生（候选2：随失效点级联）。
final recordingCountsProvider =
    FutureProvider<Map<String, int>>((ref) async {
  final counts = <String, int>{};
  for (final r in await ref.watch(dbRecordingsProvider.future)) {
    counts[r.materialId] = (counts[r.materialId] ?? 0) + 1;
  }
  return counts;
});

/// 单素材录音列表（历史页 watch；随 dbRecordingsProvider 级联刷新）。
final familyHistoryProvider =
    FutureProvider.family.autoDispose<List<Recording>, String>((ref, id) async {
  return [
    for (final r in await ref.watch(dbRecordingsProvider.future))
      if (r.materialId == id) r,
  ];
});

/// 单话题即兴尝试列表（挑战历史页 watch；随 dbAttemptsProvider 级联刷新）。
final attemptsProvider =
    FutureProvider.family.autoDispose<List<SpeechAttempt>, String>((ref, id) async {
  return [
    for (final a in await ref.watch(dbAttemptsProvider.future))
      if (a.topicId == id) a,
  ];
});

/// 全部录音列表（全部录音页 watch）。
final allRecordingsProvider =
    FutureProvider.autoDispose<List<Recording>>((ref) {
  return ref.watch(dbRecordingsProvider.future);
});

/// 全部即兴尝试（挑战录音库总览 watch）。
final allAttemptsProvider =
    FutureProvider.autoDispose<List<SpeechAttempt>>((ref) {
  return ref.watch(dbAttemptsProvider.future);
});

/// 实测题 id 集合（GLOSSARY「实测」Q17：面试模拟是实测，成绩不进画像/处方）。
/// 源 = allTopics（含用户生成）：生成的面试模拟题同样不进处方/画像（候选4）。
final assessmentTopicIdsProvider = FutureProvider<Set<String>>((ref) async {
  final topics = await ref.watch(allTopicsProvider.future);
  return {for (final t in topics) if (t.category == '面试模拟') t.id};
});

/// 能力画像（GLOSSARY）：六角雷达数据源。本地聚合历次评审，零 API 成本；
/// 随 dbAttempts/dbRecordings 级联刷新（候选2），每次评审成功后无需单独失效。
final abilityProfileProvider = FutureProvider<AbilityProfile>((ref) async {
  return abilityProfile(
    await ref.watch(dbAttemptsProvider.future),
    recordings: await ref.watch(dbRecordingsProvider.future),
    excludedTopicIds: {
      ...await ref.watch(assessmentTopicIdsProvider.future),
      ...await rehearsalTopicIdsOf(await ref.watch(allTopicsProvider.future)),
    },
  );
});

/// 「换一题」游标：处方卡跳过按钮递增，同日同角换下一道候选题（不持久化）。
final prescriptionSkipProvider = StateProvider<int>((ref) => 0);

/// 振幅采样开关（v0.12 流畅测量）：生产恒开。
/// 测试必须 override false——record 的 onAmplitudeChanged 内部是
/// Timer.periodic，widget 测试里会让 pumpAndSettle 永不 settle（挂死教训）。
final ampSamplingProvider = Provider<bool>((ref) => true);

/// 处方（GLOSSARY）：首页第一张卡的数据源。画像/题库任一更新自动重算。
/// 题库源 = allTopics（v0.8.2 定案唯一来源；候选4：此前 watch assets——
/// 用户生成题能进「接下来」卡却进不了处方，同一概念两处行为不一致）。
/// #30：v2 短板清单随行传入（选中板块第一条短板带进练前重点）。
final prescriptionProvider = FutureProvider<Prescription>((ref) async {
  final topics = await ref.watch(allTopicsProvider.future);
  final materials = await ref.watch(materialsProvider.future);
  final profile = await ref.watch(abilityProfileProvider.future);
  final skip = ref.watch(prescriptionSkipProvider);
  final now = DateTime.now();
  return prescribe(
      profile: profile,
      topics: topics,
      materials: materials,
      // 级联纪律：经唯一失效点 dbAttempts 取（旧版直读 db 靠画像 provider
      // 间接刷新，改画像 watch 就静默 stale）
      dueIds: dueTopicIds(await ref.watch(dbAttemptsProvider.future), now),
      assessmentTopicIds: await ref.watch(assessmentTopicIdsProvider.future),
      weaknesses: await ref.watch(weaknessProfileV2Provider.future),
      skip: skip,
      now: now);
});

/// 评审出炉后的「接下来」卡（短板闭环）：画像说了算出下一题，排除刚练的题。
/// #30：同处方主链路，v2 短板清单随行传入（接下来卡的练前重点个性化）。
final nextPrescriptionProvider =
    FutureProvider.family<Prescription, String>((ref, excludeId) async {
  final topics = await ref.watch(allTopicsProvider.future);
  final materials = await ref.watch(materialsProvider.future);
  final profile = await ref.watch(abilityProfileProvider.future);
  final now = DateTime.now();
  return prescribe(
      profile: profile,
      topics: topics,
      materials: materials,
      dueIds: dueTopicIds(await ref.watch(dbAttemptsProvider.future), now),
      assessmentTopicIds: await ref.watch(assessmentTopicIdsProvider.future),
      excludeIds: {excludeId},
      weaknesses: await ref.watch(weaknessProfileV2Provider.future),
      now: now);
});

/// 画像聚类可注入缝：测试用假 gen 替换 LLM；生产读 key 走真聚类。
/// v2：多带上一版清单入参（LLM 对照决定 id 延续），出参结构化短板条目。
final weaknessGenProvider = Provider<
    Future<List<WeaknessEntry>> Function(
        List<String> suggestions,
        List<WeaknessEntry> previous)>((ref) {
  return (suggestions, previous) async {
    final key = await siliconflowKey();
    if (key == null || key.isEmpty) return const <WeaknessEntry>[];
    return SiliconFlowProfileGen(key)
        .generate(suggestions: suggestions, previous: previous);
  };
});

/// 短板清单 v2（GLOSSARY「短板」：板块归属 + 稳定 id）：评审数达标后 LLM
/// 聚类共性短板，按评审数戳缓存；聚类吃上一版清单作对照（id 延续）。
/// 缓存键 weakness_profile_v2（JSON 条目串），启动遇 v1 旧键整体丢弃不迁移。
/// 返回 null = 无清单（数据不足且无旧缓存）；随 dbAttemptsProvider 级联刷新。
final weaknessProfileV2Provider =
    FutureProvider<List<WeaknessEntry>?>((ref) async {
  final attempts = await ref.watch(dbAttemptsProvider.future);
  final reviewed = attempts.where((a) => a.review != null).length;
  final prefs = await SharedPreferences.getInstance();
  // v1 → v2：旧键（清单 + 计数戳）遇之即弃，按无缓存处理，不阻塞练习
  for (final k in kWeaknessLegacyKeys) {
    if (prefs.containsKey(k)) await prefs.remove(k);
  }
  final cached =
      decodeWeaknessCache(prefs.getStringList(kWeaknessKey) ?? const []);
  final cachedCount = prefs.getInt(kWeaknessCountKey);
  // 缓存命中：评审数没变且缓存非空
  if (cached.isNotEmpty && cachedCount == reviewed) return cached;
  if (reviewed < kWeaknessMinReviews) return cached.isEmpty ? null : cached;
  try {
    final w = await ref.read(weaknessGenProvider)(
        collectSuggestions(attempts), cached);
    if (w.isEmpty) return cached.isEmpty ? null : cached;
    await prefs.setStringList(kWeaknessKey, encodeWeaknessCache(w));
    await prefs.setInt(kWeaknessCountKey, reviewed);
    return w;
  } catch (_) {
    // 聚类失败不阻塞练习：有旧清单用旧，没有就无（回退语义不变）
    return cached.isEmpty ? null : cached;
  }
});

/// 各板块评审序列（T4，#31——短板状态判定的数据接线）：dim → 该板块评审
/// （新→旧）。题板块按 primaryDim 归属；排练与无标签题不计入（详见
/// dimReviewSeries）。随 dbAttemptsProvider / allTopicsProvider 级联刷新，
/// 不另设失效点。loading 中消费方按空序列渲染（无状态行，宁缺不残）。
final weaknessDimReviewsProvider =
    FutureProvider<Map<String, List<ReviewResult>>>((ref) async {
  return dimReviewSeries(
    attempts: await ref.watch(dbAttemptsProvider.future),
    topics: await ref.watch(allTopicsProvider.future),
  );
});

/// 首页「全部素材」排序：点击多的在前；次数相同最近打开的在前；
/// 都没点过的保持素材原顺序（排在整个列表末尾段）。
List<Material2> sortByClicks(
    List<Material2> all, Map<String, MaterialStat> stats) {
  int clicksOf(String id) => stats[id]?.openCount ?? 0;
  final order = List.generate(all.length, (i) => i);
  order.sort((a, b) {
    final byClicks = clicksOf(all[b].id) - clicksOf(all[a].id);
    if (byClicks != 0) return byClicks;
    final ta = stats[all[a].id]?.lastOpenedAt;
    final tb = stats[all[b].id]?.lastOpenedAt;
    if (ta != null && tb != null) return tb.compareTo(ta);
    if (ta != null) return -1;
    if (tb != null) return 1;
    return a - b;
  });
  return [for (final i in order) all[i]];
}
