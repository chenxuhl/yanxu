import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'db.dart';

final dbProvider = Provider<AppDb>((ref) {
  final db = AppDb();
  ref.onDispose(db.close);
  return db;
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
