import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/materials.dart';
import '../data/providers.dart';
import '../data/recording_list.dart';
import 'history_page.dart' show recordingRow;

/// 全部录音（跨素材总列表）。列表数据来自 allRecordingsProvider，
/// 控制器删除后自动刷新；行 UI 复用 history 页的 recordingRow。
class RecordingsPage extends ConsumerWidget {
  const RecordingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(dbProvider);
    final playingId = ref.watch(recordingListProvider);
    final rows = ref.watch(allRecordingsProvider).valueOrNull ?? [];
    final titles = ref.watch(materialsProvider).valueOrNull;
    return Scaffold(
      appBar: AppBar(title: const Text('全部录音')),
      body: rows.isEmpty
          ? const Center(child: Text('还没有录音'))
          : ListView.builder(
              itemCount: rows.length,
              itemBuilder: (_, i) {
                final r = rows[i];
                final title = titles == null
                    ? r.materialId
                    : materialById(titles, r.materialId).title;
                return recordingRow(context, ref, db, r, r.id == playingId,
                    key: ValueKey(r.id), title: title);
              },
            ),
    );
  }
}
