import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:share_plus/share_plus.dart';

import '../data/materials.dart';
import '../data/providers.dart';
import '../pages/history_page.dart' show resolveRecordingPath;

/// 总录音列表：跨素材的所有录音，可播放/分享导出/删除。
class RecordingsPage extends ConsumerStatefulWidget {
  const RecordingsPage({super.key});

  @override
  ConsumerState<RecordingsPage> createState() => _RecordingsPageState();
}

class _RecordingsPageState extends ConsumerState<RecordingsPage> {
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
      if (!await File(path).exists()) {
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

  Future<void> _share(String storedPath) async {
    try {
      final path = await resolveRecordingPath(storedPath);
      if (!await File(path).exists()) {
        throw Exception('文件不存在');
      }
      // 系统分享面板：可存到本地文件管理器/网盘/发送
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
      appBar: AppBar(title: const Text('全部录音')),
      body: FutureBuilder(
        future: db.allRecordings(),
        builder: (_, snap) {
          final rows = snap.data ?? [];
          if (rows.isEmpty) {
            return const Center(child: Text('还没有录音'));
          }
          final titles = ref.watch(materialsProvider).valueOrNull;
          return ListView.builder(
            itemCount: rows.length,
            itemBuilder: (_, i) {
              final r = rows[i];
              final playing = _playingId == r.id;
              final title = titles
                      ?.firstWhere((m) => m.id == r.materialId,
                          orElse: () => _fallbackTitle(titles, r))
                      .title ??
                  r.materialId;
              return ListTile(
                leading: Icon(
                    playing ? Icons.graphic_eq : Icons.play_circle_outline,
                    color: playing ? Colors.red : null),
                title: Text(title, style: const TextStyle(fontSize: 15)),
                subtitle: Text(
                    '${_fmt(r.createdAt)} · ${r.durationSec} 秒${playing ? ' · 播放中' : ''}',
                    style: const TextStyle(fontSize: 12)),
                isThreeLine: false,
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
                      final path = await resolveRecordingPath(r.filePath);
                      final f = File(path);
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

  /// 素材表里找不到（素材被删）时造一个兜底显示模型。
  Material2 _fallbackTitle(List<Material2>? all, r) => Material2(
      id: r.materialId,
      title: r.materialId,
      author: '',
      body: '',
      annotated: '',
      sentences: const []);

  String _fmt(DateTime d) =>
      '${d.month}月${d.day}日 ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}
