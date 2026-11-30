import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'db.dart';
import 'materials.dart';
import 'topics.dart';

final dbProvider = Provider<AppDb>((ref) {
  final db = AppDb();
  ref.onDispose(db.close);
  return db;
});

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

/// 各话题尝试次数（topicId → 次数），列表页「已练 N 次」角标。
final attemptCountsProvider = FutureProvider<Map<String, int>>((ref) async {
  return ref.watch(dbProvider).attemptCounts();
});

/// 打卡与录音的快照，首页用。
class HomeStats {
  final int streak;
  final Recording? last;
  HomeStats(this.streak, this.last);
}

final homeStatsProvider = FutureProvider<HomeStats>((ref) async {
  final db = ref.watch(dbProvider);
  return HomeStats(await db.streak(), await db.lastRecording());
});

/// 素材点击统计（materialId → 统计行），首页排序用。
final materialStatsProvider =
    FutureProvider<Map<String, MaterialStat>>((ref) async {
  return ref.watch(dbProvider).allMaterialStats();
});

/// 各素材录音条数（materialId → 条数），首页卡片角标用。
final recordingCountsProvider =
    FutureProvider<Map<String, int>>((ref) async {
  return ref.watch(dbProvider).recordingCounts();
});

/// 单素材录音列表（历史页 watch；控制器删除后 invalidate 它刷新）。
final familyHistoryProvider =
    FutureProvider.family.autoDispose<List<Recording>, String>((ref, id) {
  return ref.watch(dbProvider).recordingsOf(id);
});

/// 单话题即兴尝试列表（挑战历史页 watch；管线回填后 invalidate 刷新）。
/// 此前历史页在 build 里直查 db——播放开关都会重拉。
final attemptsProvider =
    FutureProvider.family.autoDispose<List<SpeechAttempt>, String>((ref, id) {
  return ref.watch(dbProvider).attemptsOf(id);
});

/// 全部录音列表（全部录音页 watch）。
final allRecordingsProvider =
    FutureProvider.autoDispose<List<Recording>>((ref) {
  return ref.watch(dbProvider).allRecordings();
});

/// 全部即兴尝试（挑战录音库总览 watch）。
final allAttemptsProvider =
    FutureProvider.autoDispose<List<SpeechAttempt>>((ref) {
  return ref.watch(dbProvider).allAttempts();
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
