import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/providers.dart';

/// DB 里存的是录音文件名（老版本存的是绝对路径），统一取文件名按
/// 文档目录拼回，升级新版后路径仍有效。
Future<String> resolveRecordingPath(String stored) async {
  final dir = await getApplicationDocumentsDirectory();
  return p.join(dir.path, p.basename(stored));
}

class HistoryPage extends ConsumerStatefulWidget {
  final String materialId;
  const HistoryPage({super.key, required this.materialId});

  @override
  ConsumerState<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends ConsumerState<HistoryPage> {
  final _player = AudioPlayer();
  int? _playingId;

  @override
  void initState() {
    super.initState();
    _player.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed) {
        if (mounted) setState(() => _playingId = null);
      }
    });
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<void> _togglePlay(int id, String storedPath) async {
    if (_playingId == id) {
      await _player.stop();
      if (mounted) setState(() => _playingId = null);
      return;
    }
    setState(() => _playingId = id);
    try {
      final path = await resolveRecordingPath(storedPath);
      final file = File(path);
      if (!await file.exists()) {
        throw Exception('文件不存在');
      }
      await _player.setFilePath(path);
      await _player.play();
    } catch (e) {
      if (mounted) {
        setState(() => _playingId = null);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('播放失败：$e')));
      }
    }
  }

  /// 分享导出：系统分享面板，可存本地/发微信等。
  Future<void> _share(String storedPath) async {
    try {
      final path = await resolveRecordingPath(storedPath);
      if (!await File(path).exists()) {
        throw Exception('文件不存在');
      }
      await Share.shareXFiles([XFile(path)],
          subject: '言序跟读录音', text: '言序跟读录音');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('分享失败：$e')));
      }
    }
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
              final playing = _playingId == r.id;
              return ListTile(
                leading: Icon(
                    playing ? Icons.graphic_eq : Icons.play_circle_outline,
                    color: playing ? Colors.red : null),
                title: Text(
                    '${r.createdAt.month}月${r.createdAt.day}日 ${r.createdAt.hour}:${r.createdAt.minute}'),
                subtitle: Text('${r.durationSec} 秒' + (playing ? ' · 播放中' : '')),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(
                    icon: Icon(playing ? Icons.stop : Icons.play_arrow),
                    onPressed: () => _togglePlay(r.id, r.filePath),
                  ),
                  IconButton(
                    icon: const Icon(Icons.ios_share),
                    tooltip: '导出/分享',
                    onPressed: () => _share(r.filePath),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () async {
                      if (playing) {
                        await _player.stop();
                        setState(() => _playingId = null);
                      }
                      // 删库 + 删文件（库里存文件名，必须 resolve 回绝对路径）
                      final f = File(await resolveRecordingPath(r.filePath));
                      if (await f.exists()) await f.delete();
                      await db.deleteRecording(r.id);
                      ref.invalidate(homeStatsProvider);
                      ref.invalidate(recordingCountsProvider);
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
