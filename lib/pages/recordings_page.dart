import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/materials.dart';
import '../data/paths.dart';
import '../data/providers.dart';
import '../data/recording_list.dart';

/// 全部录音（跨素材总列表）。播放/分享/删除委托共享控制器，本页只是列表 UI 壳。
class RecordingsPage extends ConsumerWidget {
  const RecordingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(dbProvider);
    final playingId = ref.watch(recordingListProvider);
    final titles = ref.watch(materialsProvider).valueOrNull;
    return Scaffold(
      appBar: AppBar(title: const Text('全部录音')),
      body: FutureBuilder(
        future: db.allRecordings(),
        builder: (_, snap) {
          final rows = snap.data ?? [];
          if (rows.isEmpty) {
            return const Center(child: Text('还没有录音'));
          }
          return ListView.builder(
            itemCount: rows.length,
            itemBuilder: (_, i) {
              final r = rows[i];
              final title = titles
                      ?.firstWhere((m) => m.id == r.materialId,
                          orElse: () => _m(r.materialId))
                      .title ??
                  r.materialId;
              final playing = r.id == playingId;
              final controller = ref.read(recordingListProvider.notifier);
              return ListTile(
                key: ValueKey(r.id),
                leading: Icon(
                    playing ? Icons.graphic_eq : Icons.play_circle_outline,
                    color: playing ? Colors.red : null),
                title: Text(title, style: const TextStyle(fontSize: 15)),
                subtitle: Text(
                    '${fmtDateTime(r.createdAt)} · ${r.durationSec} 秒${playing ? ' · 播放中' : ''}',
                    style: const TextStyle(fontSize: 12)),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(
                    icon: Icon(playing ? Icons.stop : Icons.play_arrow),
                    onPressed: () => _guard(context,
                        () => controller.togglePlay(r.id, r.filePath)),
                  ),
                  IconButton(
                    icon: const Icon(Icons.ios_share),
                    tooltip: '导出/分享',
                    onPressed: () => _guard(
                        context, () => controller.share(r.filePath)),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => controller.delete(db, r),
                  ),
                ]),
              );
            },
          );
        },
      ),
    );
  }

  /// 统一错误提示（剥掉 Exception: 前缀）。
  Future<void> _guard(BuildContext context, Future Function() action) async {
    try {
      await action();
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('$e'.replaceFirst('Exception: ', ''))));
      }
    }
  }

  Material2 _m(String id) => Material2(
      id: id, title: id, author: '', body: '', annotated: '', sentences: const []);
}
