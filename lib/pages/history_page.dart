import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/db.dart';
import '../data/paths.dart';
import '../data/providers.dart';
import '../data/recording_list.dart';

/// 单素材录音历史。播放/分享/删除全部委托共享控制器，本页只是列表 UI 壳。
class HistoryPage extends ConsumerWidget {
  final String materialId;
  const HistoryPage({super.key, required this.materialId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(dbProvider);
    final playingId = ref.watch(recordingListProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('录音历史')),
      body: FutureBuilder(
        future: db.recordingsOf(materialId),
        builder: (_, snap) {
          final rows = snap.data ?? [];
          if (rows.isEmpty) {
            return const Center(child: Text('暂无录音'));
          }
          return ListView.builder(
            itemCount: rows.length,
            itemBuilder: (_, i) => _tile(
                context, ref, db, rows[i], rows[i].id == playingId),
          );
        },
      ),
    );
  }
}

/// 两个列表页共用的行 UI（历史页与全部录音页外观一致）。
Widget _tile(BuildContext context, WidgetRef ref, AppDb db, Recording r,
    bool playing) {
  final controller = ref.read(recordingListProvider.notifier);
  return ListTile(
    leading: Icon(playing ? Icons.graphic_eq : Icons.play_circle_outline,
        color: playing ? Colors.red : null),
    title: Text(fmtDateTime(r.createdAt), style: const TextStyle(fontSize: 14)),
    subtitle:
        Text('${r.durationSec} 秒${playing ? ' · 播放中' : ''}',
            style: const TextStyle(fontSize: 12)),
    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
      IconButton(
        icon: Icon(playing ? Icons.stop : Icons.play_arrow),
        onPressed: () async {
          try {
            await controller.togglePlay(r.id, r.filePath);
          } catch (e) {
            if (context.mounted) {
              ScaffoldMessenger.of(context)
                  .showSnackBar(SnackBar(content: Text('$e'.replaceFirst('Exception: ', ''))));
            }
          }
        },
      ),
      IconButton(
        icon: const Icon(Icons.ios_share),
        tooltip: '导出/分享',
        onPressed: () async {
          try {
            await controller.share(r.filePath);
          } catch (e) {
            if (context.mounted) {
              ScaffoldMessenger.of(context)
                  .showSnackBar(SnackBar(content: Text('$e'.replaceFirst('Exception: ', ''))));
            }
          }
        },
      ),
      IconButton(
        icon: const Icon(Icons.delete_outline),
        onPressed: () async {
          await controller.delete(db, r);
        },
      ),
    ]),
  );
}
