import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/materials.dart';
import '../data/providers.dart';
import 'history_page.dart' show resolveRecordingPath;

/// 滚速：按人的读速定义，单位「行/分钟」。字号变化时按行高等比缩放，读速恒定。
/// 参考锚点：中文正常朗读 ~240字/分；一行约16字 → 正常 ≈ 15行/分。
/// 范围 6~36 行/分 对应 0.4x~2.4x 正常读速，对数刻度 10 档。
const minLinesPerMin = 6.0;
const maxLinesPerMin = 36.0;
const speedDivisions = 10;
/// UI 展示用的行高因子（与 Text height: 2.0 一致）
const textHeightFactor = 2.0;
/// 正常读速基准（用于档位标签）
const normalLinesPerMin = 15.0;

double linesPerMinOfSlider(double t) =>
    minLinesPerMin * math.pow(maxLinesPerMin / minLinesPerMin, t).toDouble();
double sliderOfLinesPerMin(double s) =>
    (math.log(s / minLinesPerMin) / math.log(maxLinesPerMin / minLinesPerMin))
        .clamp(0.0, 1.0);

/// 行/分 → 像素/秒（随字号缩放）
double pxPerSecOf(double linesPerMin, double fontSize) =>
    linesPerMin / 60.0 * fontSize * textHeightFactor;

class ReaderPage extends ConsumerStatefulWidget {
  final String materialId;
  const ReaderPage({super.key, required this.materialId});

  @override
  ConsumerState<ReaderPage> createState() => _ReaderPageState();
}

class _ReaderPageState extends ConsumerState<ReaderPage>
    with SingleTickerProviderStateMixin {
  final _scroll = ScrollController();
  final _recorder = AudioRecorder();
  final _player = AudioPlayer();
  late final AnimationController _ticker =
      AnimationController(vsync: this, duration: const Duration(seconds: 1))
        ..addListener(_onTick);
  double _speedT = 0.62; // 拉杆位置 0~1（对数刻度），默认≈15行/分即正常读速
  double _fontSize = 22; // 默认字号，可 A-/+ 调并持久化
  static const _fontKey = 'reader_font_size';
  static const _speedKey = 'reader_speed_t';
  bool _recording = false;
  bool _paused = false;
  DateTime? _startAt;
  Duration _accumulated = Duration.zero;
  String? _path;
  bool _reachedEnd = false;
  bool _userDragging = false;
  bool _playingLast = false;
  DateTime? _lastFrame;

  @override
  void dispose() {
    _ticker.dispose();
    _scroll.dispose();
    _recorder.dispose();
    _player.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _restorePrefs();
    // 回放自然结束时复位按钮状态
    _player.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed && mounted) {
        setState(() => _playingLast = false);
      }
    });
    // 点击计数：进入跟读页记一次，首页「全部素材」按此频率排序
    ref
        .read(dbProvider)
        .recordOpen(widget.materialId)
        .then((_) {
      if (mounted) ref.invalidate(materialStatsProvider);
    });
  }

  Future<void> _restorePrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final size = prefs.getDouble(_fontKey);
    final speedT = prefs.getDouble(_speedKey);
    if (mounted) {
      setState(() {
        if (size != null) _fontSize = size;
        if (speedT != null) _speedT = speedT;
      });
    }
  }

  Future<void> _bumpFontSize(double delta) async {
    final next = (_fontSize + delta).clamp(16.0, 44.0);
    setState(() => _fontSize = next);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_fontKey, next);
  }

  /// 当前速度（行/分）
  double get _linesPerMin => linesPerMinOfSlider(_speedT);

  /// 每帧回调：自算帧间隔（AnimationController.repeat 的 lastElapsedDuration 是累计值，不能当 dt 用）。
  DateTime? _lastSecShown; // 秒数显示节流
  void _onTick() {
    if (_paused || _userDragging || !_scroll.hasClients) return;
    final now = DateTime.now();
    final dt = _lastFrame == null ? 1 / 60 : now.difference(_lastFrame!).inMicroseconds / 1e6;
    _lastFrame = now;
    // 录音中每秒刷新一次计时显示
    if (_recording && now.difference(_lastSecShown ?? _startAt!).inSeconds >= 1) {
      _lastSecShown = now;
      setState(() {});
    }
    if (dt <= 0 || dt > 0.5) return; // 切后台回来不猛冲
    final pos = _scroll.position;
    if (pos.pixels >= pos.maxScrollExtent - 0.5) {
      if (!_reachedEnd) {
        setState(() => _reachedEnd = true);
      }
      return; // 到底后停住，不回跳
    }
    // 速度锚定读速：行/分 × 当前行高 → 像素/秒，字号变化读速不变
    final pxPerSec = pxPerSecOf(_linesPerMin, _fontSize);
    final target =
        math.min(pos.pixels + pxPerSec * dt, pos.maxScrollExtent);
    // jumpTo 每帧直设（公开 API），vsync 对齐无阶梯感
    pos.jumpTo(target);
  }

  /// 文件名安全化：去掉路径非法字符，限长防超文件系统上限。
  String _safeFileName(String s) => s
      .replaceAll(RegExp(r'[\\/:*?"<>|\s]'), '_')
      .substring(0, s.length > 30 ? 30 : s.length);

  String _two(int n) => n.toString().padLeft(2, '0');

  Future<void> _toggleRecord() async {
    if (_recording) {
      // 结束：未暂停则补上最后一段时长；已暂停的时长在 pause 时已累计
      if (!_paused) {
        _accumulated += DateTime.now().difference(_startAt!);
      }
      _ticker.stop();
      await _recorder.stop();
      setState(() => _recording = false);
      final sec = _accumulated.inSeconds;
      if (sec >= 10) {
        // 入库只存文件名；播放时用文档目录拼回绝对路径，
        // 升级新版后容器路径变化也不会让历史录音失效
        await ref
            .read(dbProvider)
            .addRecording(widget.materialId, p.basename(_path!), sec);
        ref.invalidate(homeStatsProvider);
        ref.invalidate(recordingCountsProvider);
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('已保存，打卡 +1')));
        }
      } else if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('不足 10 秒，未打卡')));
      }
    } else {
      final dir = await getApplicationDocumentsDirectory();
      // 文件名 = 素材标题 + 时间（如 滕王阁序_20261117_153012.m4a）
      final m = ref.read(materialsProvider).valueOrNull
          ?.firstWhere((x) => x.id == widget.materialId);
      final title = _safeFileName(m?.title ?? widget.materialId);
      final now = DateTime.now();
      final stamp = '${now.year}${_two(now.month)}${_two(now.day)}_'
          '${_two(now.hour)}${_two(now.minute)}${_two(now.second)}';
      _path = p.join(dir.path, '${title}_$stamp.m4a');
      if (await _recorder.hasPermission()) {
        // 显式 AAC-LC + m4a 容器，避免默认编码器与容器不匹配导致文件不可播
        await _recorder.start(
            const RecordConfig(
                encoder: AudioEncoder.aacLc,
                sampleRate: 44100,
                numChannels: 1,
                bitRate: 64000),
            path: _path!);
        _startAt = DateTime.now();
        _accumulated = Duration.zero;
        setState(() {
          _recording = true;
          _paused = false;
          _reachedEnd = false;
        });
        _ticker.forward(from: 0);
        _ticker.repeat();
        _lastFrame = null;
      }
    }
  }

  /// 暂停/继续：用平台原生 pause/resume，不动录音会话（stop+重启会损坏容器）。
  Future<void> _togglePause() async {
    if (!_recording) return;
    if (_paused) {
      await _recorder.resume();
      _startAt = DateTime.now(); // 继续计时
      setState(() => _paused = false);
      _ticker.forward(from: 0);
      _ticker.repeat();
      _lastFrame = null;
    } else {
      _accumulated += DateTime.now().difference(_startAt!);
      await _recorder.pause();
      setState(() => _paused = true);
      _ticker.stop();
    }
  }

  /// 回放：查库取本素材最近一次录音（不依赖本次会话）。
  Future<void> _togglePlayLast() async {
    if (_playingLast) {
      await _player.stop();
      if (mounted) setState(() => _playingLast = false);
      return;
    }
    if (_recording) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('录音中，先结束录音再回放')));
      }
      return;
    }
    final last = await ref.read(dbProvider).lastRecordingOf(widget.materialId);
    if (last == null) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('还没有这篇的录音')));
      }
      return;
    }
    setState(() => _playingLast = true);
    try {
      final path = await resolveRecordingPath(last.filePath);
      if (!await File(path).exists()) {
        throw Exception('文件不存在');
      }
      await _player.setFilePath(path);
      await _player.play();
    } catch (e) {
      if (mounted) {
        setState(() => _playingLast = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('回放失败：$e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final materials = ref.watch(materialsProvider);
    return PopScope(
      canPop: !_recording,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        // 录音中返回：确认后再走，防止误触丢录音
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('正在录音'),
            content: const Text('离开页面将丢弃本次录音，确定吗？'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('继续录音'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('丢弃并离开'),
              ),
            ],
          ),
        );
        if (ok == true && mounted) {
          await _recorder.stop();
          _ticker.stop();
          if (context.mounted) Navigator.pop(context);
        }
      },
      child: Scaffold(
      appBar: AppBar(
        title: Text(materials.valueOrNull
                ?.firstWhere((m) => m.id == widget.materialId)
                .title ??
            ''),
        actions: [
          IconButton(
            icon: const Icon(Icons.text_decrease),
            tooltip: '减小字号',
            onPressed: () => _bumpFontSize(-2),
          ),
          IconButton(
            icon: const Icon(Icons.text_increase),
            tooltip: '增大字号',
            onPressed: () => _bumpFontSize(2),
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
              // 手动拖动时暂停自动滚，抬手 600ms 后恢复，避免打架
              child: Listener(
                onPointerDown: (_) => _userDragging = true,
                onPointerUp: (_) =>
                    Future.delayed(const Duration(milliseconds: 600), () {
                  if (mounted) _userDragging = false;
                }),
                child: SingleChildScrollView(
                  controller: _scroll,
                  physics: const ClampingScrollPhysics(),
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    m.annotated,
                    style: TextStyle(fontSize: _fontSize, height: 2.0),
                  ),
                ),
              ),
            ),
            // 滚速拉杆（对数刻度，锚定人的读速）
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(children: [
                Row(children: [
                  const Text('慢'),
                  Expanded(
                    child: Slider(
                      value: _speedT,
                      divisions: speedDivisions - 1,
                      label: _speedLabel(),
                      onChanged: (v) {
                        setState(() => _speedT = v);
                        _saveSpeed(v);
                      },
                    ),
                  ),
                  const Text('快'),
                ]),
                Text(
                    '${_linesPerMin.round()} 行/分 · 正常读速的 ${(_linesPerMin / normalLinesPerMin).toStringAsFixed(1)} 倍',
                    style: TextStyle(
                        fontSize: 11, color: Theme.of(context).hintColor)),
              ]),
            ),
            // 状态提示
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                _reachedEnd
                    ? '已读到底部'
                    : _recording
                        ? (_paused
                            ? '已暂停 ${_accumulated.inSeconds}s'
                            : '录音中 ${_accumulated.inSeconds + DateTime.now().difference(_startAt!).inSeconds}s')
                        : '准备就绪',
                style: TextStyle(
                    fontSize: 13,
                    color: _recording && !_paused
                        ? Colors.red
                        : Theme.of(context).hintColor),
              ),
            ),
            if (_reachedEnd)
              TextButton(
                onPressed: () {
                  _scroll.jumpTo(0);
                  setState(() => _reachedEnd = false);
                },
                child: const Text('回到顶部'),
              ),
            // 控制条：暂停（左）· 录音大圆钮（中）· 回放（右）
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  // 暂停/继续
                  TextButton.icon(
                    onPressed: _recording ? _togglePause : null,
                    icon: Icon(_paused ? Icons.play_arrow : Icons.pause),
                    label: Text(_paused ? '继续' : '暂停'),
                  ),
                  // 录音钮：唯一大圆钮，录音中红色
                  GestureDetector(
                    onLongPress: _recording ? _toggleRecord : null,
                    child: CircleAvatar(
                      radius: 30,
                      backgroundColor: _recording ? Colors.red : null,
                      child: IconButton(
                        icon: Icon(_recording ? Icons.stop : Icons.mic,
                            size: 30),
                        color: _recording ? Colors.white : null,
                        onPressed: _toggleRecord,
                      ),
                    ),
                  ),
                  // 回放：播放本素材最近一次录音（从库里查，不依赖本次会话）
                  TextButton.icon(
                    onPressed: _togglePlayLast,
                    icon: Icon(_playingLast ? Icons.stop : Icons.volume_up),
                    label: Text(_playingLast ? '停止' : '回放'),
                  ),
                ],
              ),
            ),
          ]);
        },
      ),
      ),
    );
  }

  String _speedLabel() {
    final x = _linesPerMin / normalLinesPerMin;
    return '${x.toStringAsFixed(1)}x';
  }

  Future<void> _saveSpeed(double t) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_speedKey, t);
  }
}
