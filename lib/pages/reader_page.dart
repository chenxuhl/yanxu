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

/// 滚速：像素/秒，10 档拉杆范围
const _minSpeed = 20.0;
const _maxSpeed = 200.0;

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
  double _speed = 70;
  double _fontSize = 26;
  bool _recording = false;
  bool _paused = false;
  DateTime? _startAt;
  Duration _accumulated = Duration.zero;
  DateTime? _pauseStart;
  String? _path;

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
      // 结束
      if (_paused) {
        _accumulated += DateTime.now().difference(_pauseStart!);
      } else {
        _accumulated += DateTime.now().difference(_startAt!);
      }
      _ticker?.cancel();
      await _recorder.stop();
      setState(() => _recording = false);
      final sec = _accumulated.inSeconds;
      if (sec >= 10) {
        await ref.read(dbProvider).addRecording(widget.materialId, _path!, sec);
        ref.invalidate(homeStatsProvider);
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('已保存，打卡 +1')));
        }
      } else if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('不足 10 秒，未打卡')));
      }
    } else {
      // 开始
      final dir = await getApplicationDocumentsDirectory();
      _path = p.join(dir.path,
          'rec_${widget.materialId}_${DateTime.now().millisecondsSinceEpoch}.m4a');
      if (await _recorder.hasPermission()) {
        await _recorder.start(const RecordConfig(), path: _path!);
        _startAt = DateTime.now();
        _accumulated = Duration.zero;
        setState(() {
          _recording = true;
          _paused = false;
        });
        _startTicker();
      }
    }
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (!_paused && _scroll.hasClients) {
        _scroll.position.jumpTo(
            (_scroll.offset + _speed * 0.1).clamp(0.0, _scroll.position.maxScrollExtent));
      }
    });
  }

  Future<void> _togglePause() async {
    if (!_recording) return;
    if (_paused) {
      // 继续：恢复录音 + 滚动
      await _recorder.start(const RecordConfig(), path: _path!);
      _accumulated += DateTime.now().difference(_pauseStart!);
      setState(() => _paused = false);
    } else {
      // 暂停：停录音 + 停滚动（时长已累计）
      _accumulated += DateTime.now().difference(_startAt!);
      await _recorder.stop();
      _pauseStart = DateTime.now();
      setState(() => _paused = true);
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
      appBar: AppBar(
        title: Text(materials.valueOrNull
                ?.firstWhere((m) => m.id == widget.materialId)
                .title ??
            ''),
        actions: [
          IconButton(
            icon: const Icon(Icons.text_decrease),
            tooltip: '减小字号',
            onPressed: () => setState(() =>
                _fontSize = (_fontSize - 2).clamp(16.0, 44.0)),
          ),
          IconButton(
            icon: const Icon(Icons.text_increase),
            tooltip: '增大字号',
            onPressed: () => setState(() =>
                _fontSize = (_fontSize + 2).clamp(16.0, 44.0)),
          ),
          IconButton(
            icon: const Icon(Icons.history),
            onPressed: () => context.push('/history/${widget.materialId}'),
          ),
        ],
      ),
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
                  style: TextStyle(fontSize: _fontSize, height: 2.0),
                ),
              ),
            ),
            // 滚速拉杆
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(children: [
                const Text('慢'),
                Expanded(
                  child: Slider(
                    value: _speed,
                    min: _minSpeed,
                    max: _maxSpeed,
                    divisions: 9,
                    label: _speedLabel(),
                    onChanged: (_) {},
                    onChangeEnd: (v) => setState(() => _speed = v),
                  ),
                ),
                const Text('快'),
              ]),
            ),
            // 控制条
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  IconButton.filled(
                    icon: Icon(_recording ? Icons.stop : Icons.mic),
                    tooltip: _recording ? '结束' : '录音',
                    onPressed: _toggleRecord,
                  ),
                  IconButton.filled(
                    icon: Icon(_paused ? Icons.play_arrow : Icons.pause),
                    tooltip: _paused ? '继续' : '暂停',
                    onPressed: _recording ? _togglePause : null,
                  ),
                  IconButton(
                    icon: const Icon(Icons.volume_up),
                    tooltip: '回放上一次',
                    onPressed: _path == null ? null : _playLast,
                  ),
                ],
              ),
            ),
          ]);
        },
      ),
    );
  }

  String _speedLabel() => '${_speed.round()}';
}
