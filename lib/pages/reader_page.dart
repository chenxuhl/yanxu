import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/materials.dart';
import '../data/providers.dart';
import '../data/recording_session.dart';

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
/// ≥10 秒入库/打卡的产品规则（纯常量，测试锁住）
const minRecordingSec = 10;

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
  RecordingSession? _session;
  late final AnimationController _ticker =
      AnimationController(vsync: this, duration: const Duration(seconds: 1))
        ..addListener(_onTick);
  double _speedT = 0.62; // 拉杆位置 0~1（对数刻度），默认≈正常读速
  double _fontSize = 22;
  static const _fontKey = 'reader_font_size';
  static const _speedKey = 'reader_speed_t';
  bool _reachedEnd = false;
  bool _userDragging = false;
  DateTime? _lastFrame;
  Timer? _dragReleaseTimer; // 可取消：修复快速二次拖动竞态

  @override
  void initState() {
    super.initState();
    _restorePrefs();
    _scroll.addListener(_onScroll); // 手动滚回顶部重置「已到底部」
    ref.read(dbProvider).recordOpen(widget.materialId).then((_) {
      if (mounted) ref.invalidate(materialStatsProvider);
    });
  }

  @override
  void dispose() {
    _ticker.dispose();
    _dragReleaseTimer?.cancel();
    _scroll.dispose();
    _session?.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_reachedEnd && _scroll.hasClients &&
        _scroll.position.pixels < _scroll.position.maxScrollExtent - 40) {
      setState(() => _reachedEnd = false);
    }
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

  double get _linesPerMin => linesPerMinOfSlider(_speedT);

  /// 每帧回调：帧间隔自算（AnimationController.repeat 的 lastElapsedDuration 是累计值）。
  void _onTick() {
    final now = DateTime.now();
    // 会话计时每秒刷新一次显示
    final s = _session;
    if (s != null && s.isActive &&
        now.difference(_lastSecShown ?? now).inSeconds >= 1) {
      _lastSecShown = now;
      if (mounted) setState(() {});
    }
    if (s == null || s.isPaused || _userDragging || !_scroll.hasClients) return;
    final dt = _lastFrame == null
        ? 1 / 60
        : now.difference(_lastFrame!).inMicroseconds / 1e6;
    _lastFrame = now;
    if (dt <= 0 || dt > 0.5) return; // 切后台回来不猛冲
    final pos = _scroll.position;
    if (pos.pixels >= pos.maxScrollExtent - 0.5) {
      if (!_reachedEnd) setState(() => _reachedEnd = true);
      return;
    }
    final pxPerSec = pxPerSecOf(_linesPerMin, _fontSize);
    pos.jumpTo(math.min(pos.pixels + pxPerSec * dt, pos.maxScrollExtent));
  }

  DateTime? _lastSecShown;

  void _onDragStart() {
    _dragReleaseTimer?.cancel(); // 修复：取消未触发的清除，避免和手指打架
    _userDragging = true;
  }

  void _onDragEnd() {
    _dragReleaseTimer?.cancel();
    _dragReleaseTimer = Timer(const Duration(milliseconds: 600), () {
      if (mounted) _userDragging = false;
    });
  }

  Future<void> _toggleRecord() async {
    final s = _session;
    if (s != null && s.isActive) {
      // 结束
      _ticker.stop();
      final (dur, ok) = await s.stop();
      if (!mounted) return;
      setState(() {});
      final sec = dur.inSeconds;
      if (sec >= minRecordingSec && ok) {
        await ref
            .read(dbProvider)
            .addRecording(widget.materialId, p.basename(s.path), sec);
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
      // 开始
      final dir = await getApplicationDocumentsDirectory();
      final title = ref.read(materialsProvider).valueOrNull
              ?.firstWhere((x) => x.id == widget.materialId, orElse: () => _m(widget.materialId))
              .title ??
          widget.materialId;
      final session = RecordingSession(
          clock: DateTime.now,
          path: p.join(dir.path, recordingFileName(title, DateTime.now())));
      final started = await session.start();
      if (!mounted) {
        await session.discard();
        return;
      }
      if (!started) {
        await session.dispose();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('未授予录音权限，请在系统设置中开启')));
        }
        return;
      }
      _session = session;
      _lastSecShown = null;
      setState(() => _reachedEnd = false);
      _ticker.forward(from: 0);
      _ticker.repeat();
      _lastFrame = null;
    }
  }

  Material2 _m(String id) => Material2(
      id: id, title: id, author: '', body: '', annotated: '', sentences: const []);

  Future<void> _togglePause() async {
    final s = _session;
    if (s == null || !s.isActive) return;
    if (s.isPaused) {
      await s.resume();
      _ticker.forward(from: 0);
      _ticker.repeat();
      _lastFrame = null;
    } else {
      await s.pause();
      _ticker.stop();
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final materials = ref.watch(materialsProvider);
    final session = _session;
    final recording = session?.isActive ?? false;
    final paused = session?.isPaused ?? false;
    return PopScope(
      canPop: !recording,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('正在录音'),
            content: const Text('离开页面将丢弃本次录音，确定吗？'),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('继续录音')),
              TextButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('丢弃并离开')),
            ],
          ),
        );
        // 丢弃：删半成品文件（修复泄漏）再离开
        if (ok == true && mounted && _session != null) {
          _ticker.stop();
          await _session!.discard();
          if (context.mounted) Navigator.pop(context);
        }
      },
      child: Scaffold(
      appBar: AppBar(
        title: Text(materials.valueOrNull
                ?.firstWhere((m) => m.id == widget.materialId, orElse: () => _m(widget.materialId))
                .title ??
            widget.materialId),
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
          final m = all.firstWhere((x) => x.id == widget.materialId,
              orElse: () => _m(widget.materialId));
          return Column(children: [
            Expanded(
              // 手动拖动时暂停自动滚（可取消 Timer，防竞态）
              child: Listener(
                onPointerDown: (_) => _onDragStart(),
                onPointerUp: (_) => _onDragEnd(),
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
            // 状态提示（时长唯一公式：session.elapsed()）
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                _reachedEnd
                    ? '已读到底部'
                    : recording
                        ? (paused
                            ? '已暂停 ${session!.elapsed().inSeconds}s'
                            : '录音中 ${session!.elapsed().inSeconds}s')
                        : '准备就绪',
                style: TextStyle(
                    fontSize: 13,
                    color: recording && !paused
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
            // 控制条：未录音=居中录音钮；录音中=结束/暂停等大分居两侧
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, anim) => FadeTransition(
                  opacity: anim,
                  child: ScaleTransition(
                      scale: Tween(begin: 0.92, end: 1.0).animate(anim),
                      child: child),
                ),
                child: recording
                    ? Row(
                        key: const ValueKey('recording-bar'),
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.red,
                                minimumSize: const Size.fromHeight(56),
                              ),
                              icon: const Icon(Icons.stop, size: 28),
                              label: const Text('结束',
                                  style: TextStyle(fontSize: 17)),
                              onPressed: _toggleRecord,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: FilledButton.tonalIcon(
                              style: FilledButton.styleFrom(
                                minimumSize: const Size.fromHeight(56),
                              ),
                              icon: Icon(
                                  paused ? Icons.play_arrow : Icons.pause,
                                  size: 28),
                              label: Text(paused ? '继续' : '暂停',
                                  style: const TextStyle(fontSize: 17)),
                              onPressed: _togglePause,
                            ),
                          ),
                        ],
                      )
                    : Center(
                        key: const ValueKey('idle-bar'),
                        child: CircleAvatar(
                          radius: 36,
                          backgroundColor: Theme.of(context)
                              .colorScheme
                              .primaryContainer,
                          child: IconButton(
                            icon: const Icon(Icons.mic, size: 34),
                            color: Theme.of(context)
                                .colorScheme
                                .onPrimaryContainer,
                            onPressed: _toggleRecord,
                          ),
                        ),
                      ),
              ),
            ),
          ]);
        },
      ),
      ),
    );
  }

  String _speedLabel() =>
      '${(_linesPerMin / normalLinesPerMin).toStringAsFixed(1)}x';

  Future<void> _saveSpeed(double t) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_speedKey, t);
  }
}
