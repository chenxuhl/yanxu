import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../data/materials.dart';
import '../data/providers.dart';

/// 滚速档位：像素/秒
const _speeds = [40.0, 70.0, 110.0, 160.0];

class ReaderPage extends ConsumerStatefulWidget {
  final String materialId;
  const ReaderPage({super.key, required this.materialId});

  @override
  ConsumerState<ReaderPage> createState() => _ReaderPageState();
}

class _ReaderPageState extends ConsumerState<ReaderPage> {
  final _scroll = ScrollController();
  final _recorder = AudioRecorder();
  final _player = AudioPlayer();
  Timer? _ticker;
  double _speed = _speeds[1];
  bool _recording = false;
  DateTime? _startAt;
  String? _path;
  int _elapsedSec = 0;

  @override
  void dispose() {
    _ticker?.cancel();
    _scroll.dispose();
    _recorder.dispose();
    _player.dispose();
    super.dispose();
  }

  Future<void> _toggleRecord() async {
    if (_recording) {
      await _recorder.stop();
      _ticker?.cancel();
      setState(() => _recording = false);
      final sec = DateTime.now().difference(_startAt!).inSeconds;
      if (sec >= 10) {
        await ref.read(dbProvider).addRecording(widget.materialId, _path!, sec);
        ref.invalidate(homeStatsProvider);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('已保存，连续打卡 +1')));
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('不足 10 秒，未打卡')));
        }
      }
    } else {
      final dir = await getApplicationDocumentsDirectory();
      _path = p.join(dir.path,
          'rec_${widget.materialId}_${DateTime.now().millisecondsSinceEpoch}.m4a');
      if (await _recorder.hasPermission()) {
        await _recorder.start(
          const RecordConfig(),
          path: _path!,
        );
        _startAt = DateTime.now();
        setState(() {
          _recording = true;
          _elapsedSec = 0;
        });
        _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
          setState(() => _elapsedSec++);
          if (_scroll.hasClients) {
            _scroll.position.jumpTo(_scroll.offset + _speed);
          }
        });
      }
    }
  }

  Future<void> _playLast() async {
    if (_path != null) {
      await _player.setFilePath(_path!);
      await _player.play();
    }
  }

  @override
  Widget build(BuildContext context) {
    final materials = ref.watch(materialsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(materials.valueOrNull
              ?.firstWhere((m) => m.id == widget.materialId)
              .title ??
          '')),
      body: materials.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('加载失败: $e')),
        data: (all) {
          final m = all.firstWhere((x) => x.id == widget.materialId);
          return Column(children: [
            Expanded(
              child: SingleChildScrollView(
                controller: _scroll,
                padding: const EdgeInsets.all(24),
                child: Text(
                  m.annotated,
                  style: const TextStyle(fontSize: 26, height: 2.0),
                ),
              ),
            ),
            if (_recording)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('$_elapsedSec 秒',
                    style: Theme.of(context).textTheme.bodySmall),
              ),
            Wrap(
              spacing: 8,
              alignment: WrapAlignment.center,
              children: [
                for (final s in _speeds)
                  ChoiceChip(
                    label: Text(['慢', '中', '快', '极速'][
                        _speeds.indexOf(s)]),
                    selected: _speed == s,
                    onSelected: _recording
                        ? null
                        : (_) => setState(() => _speed = s),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  IconButton.filled(
                    icon: Icon(_recording ? Icons.stop : Icons.mic),
                    onPressed: _toggleRecord,
                  ),
                  IconButton(
                    icon: const Icon(Icons.volume_up),
                    onPressed: _path == null ? null : _playLast,
                  ),
                  IconButton(
                    icon: const Icon(Icons.history),
                    onPressed: () =>
                        context.go('/history/${widget.materialId}'),
                  ),
                ],
              ),
            ),
          ]);
        },
      ),
    );
  }
}
