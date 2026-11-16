import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

import '../data/providers.dart';

class HistoryPage extends ConsumerStatefulWidget {
  final String materialId;
  const HistoryPage({super.key, required this.materialId});

  @override
  ConsumerState<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends ConsumerState<HistoryPage> {
  final _player = AudioPlayer();

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final db = ref.watch(dbProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('录音历史')),
      body: FutureBuilder(
        future: db.recordingsOf(widget.materialId),
        builder: (_, snap) {
          final rows = snap.data ?? [];
          if (rows.isEmpty) {
            return const Center(child: Text('暂无录音'));
          }
          return ListView.builder(
            itemCount: rows.length,
            itemBuilder: (_, i) {
              final r = rows[i];
              return ListTile(
                leading: const Icon(Icons.graphic_eq),
                title: Text(
                    '${r.createdAt.month}月${r.createdAt.day}日 ${r.createdAt.hour}:${r.createdAt.minute}'),
                subtitle: Text('${r.durationSec} 秒'),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(
                    icon: const Icon(Icons.play_arrow),
                    onPressed: () async {
                      await _player.setFilePath(r.filePath);
                      await _player.play();
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () async {
                      await db.deleteRecording(r.id);
                      ref.invalidate(homeStatsProvider);
                      setState(() {});
                    },
                  ),
                ]),
              );
            },
          );
        },
      ),
    );
  }
}
