import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../widgets/app_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/materials.dart';
import '../data/providers.dart';
import '../services/articulation_meter.dart';
import '../services/siliconflow.dart'
    show SiliconFlowTranscript, siliconflowKey;
import '../widgets/app_colors.dart';
import '../widgets/app_typography.dart';
import '../data/recording_session.dart';
import '../widgets/circle_button.dart'
    show CircleButton, confirmDiscardRecording;
import '../widgets/motion.dart';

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
  late final AnimationController _ticker = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  )..addListener(_onTick);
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
    if (_reachedEnd &&
        _scroll.hasClients &&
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
  int _shownSec = -1; // 已显示的秒数，变化才 setState（修复：时间戳比较永假导致计时不跳）
  void _onTick() {
    final now = DateTime.now();
    // 会话计时：实际秒数变了才刷新
    final s = _session;
    if (s != null && s.isActive) {
      final sec = s.elapsed().inSeconds;
      if (sec != _shownSec) {
        _shownSec = sec;
        if (mounted) setState(() {});
      }
    }
    if (s == null || s.isPaused || _userDragging || !_scroll.hasClients) return;
    final dt = _lastFrame == null
        ? 1 / 60
        : now.difference(_lastFrame!).inMicroseconds / 1e6;
    _lastFrame = now;
    if (dt <= 0 || dt > 0.5) return; // 切后台回来不猛冲
    final pos = _scroll.position;
    // 内容不足一屏（maxScrollExtent==0）时谈不上「到底」，否则每帧误置 _reachedEnd
    if (pos.maxScrollExtent <= 0) return;
    if (pos.pixels >= pos.maxScrollExtent - 0.5) {
      if (!_reachedEnd) setState(() => _reachedEnd = true);
      return;
    }
    final pxPerSec = pxPerSecOf(_linesPerMin, _fontSize);
    pos.jumpTo(math.min(pos.pixels + pxPerSec * dt, pos.maxScrollExtent));
  }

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
        final recId = await ref
            .read(dbProvider)
            .addRecording(widget.materialId, p.basename(s.path), sec);
        ref.invalidate(practiceProgressProvider);
        ref.invalidate(recordingCountsProvider);
        // v0.13 吐字近似：后台转写 vs 原文比对（无 key 静默跳过，跟读保持离线习惯）
        unawaited(_articulate(recId, p.basename(s.path)));
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('已保存，打卡 +1'),
              // 短板闭环：跟读收尾固定引导去即兴（迁移到综合输出，不走处方防专项打转）
              action: SnackBarAction(
                label: '去即兴挑战',
                onPressed: () {
                  // snackbar 活得比页面久，pop 后点 action 防卸载 context
                  if (context.mounted) context.push('/topics');
                },
              ),
            ),
          );
        }
      } else if (mounted) {
        // stop 失败（文件不完整已清理）与时长不足分开提示，不再误报
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ok ? '不足 10 秒，未打卡' : '录音保存失败，请重试')),
        );
      }
      // 会话用完即弃：release 平台录音器，防每次录音泄漏一个
      await s.dispose();
      if (s == _session) _session = null;
      if (mounted) setState(() {});
    } else {
      // 开始：乐观 UI——先切录音界面（点击即响应，不等平台通道往返），
      // 录音器在后台启动；失败则回滚界面并提示
      final ms = ref.read(materialsProvider).valueOrNull;
      final title = ms == null
          ? widget.materialId
          : materialById(ms, widget.materialId).title;
      final session = RecordingSession(
        clock: ref.read(clockProvider),
        path: p.join('recs', recordingFileName(title, DateTime.now())),
      );
      _session = session;
      _shownSec = -1;
      setState(() => _reachedEnd = false);
      _ticker.forward(from: 0);
      _ticker.repeat();
      _lastFrame = null;

      bool started = false;
      try {
        // 文档目录解析 + 启动录音器（原为点击路径上的两次 await，感知卡顿来源）
        final dir = await getApplicationDocumentsDirectory();
        session.retargetPath(p.join(dir.path, p.basename(session.path)));
        started = await session.start();
      } catch (_) {
        started = false;
      }
      if (!mounted) {
        await session.dispose();
        return;
      }
      if (!started) {
        await session.discard();
        await session.dispose();
        _session = null;
        _ticker.stop();
        setState(() {});
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('无法开始录音：请检查麦克风权限')));
      }
    }
  }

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

  /// v0.13 吐字近似（GLOSSARY Q21）：转写跟读录音与原文逐字比对打分。
  /// 失败静默——跟读本身不依赖网络，测评是增量能力；无 key 同样静默跳过。
  Future<void> _articulate(int recId, String fileName) async {
    try {
      final key = await siliconflowKey();
      if (key == null || key.isEmpty) return;
      final dir = await getApplicationDocumentsDirectory();
      final transcript = await SiliconFlowTranscript(key)
          .transcribe(p.join(dir.path, fileName));
      final materials = ref.read(materialsProvider).valueOrNull;
      if (materials == null) return;
      final m = materialById(materials, widget.materialId);
      final stats = articulationOf(m.body, transcript);
      if (stats.transcriptChars < 10) return; // 转写几乎为空，不误导
      await ref
          .read(dbProvider)
          .updateRecordingArticulation(recId, transcript, stats.accuracy);
      if (!mounted) return;
      ref.invalidate(abilityProfileProvider);
      ref.invalidate(allRecordingsProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '吐字测评（近似）：读对 ${stats.matchedChars}/${stats.transcriptChars} 字，'
            '${(stats.accuracy * 10).toStringAsFixed(0)} 分',
          ),
          action: SnackBarAction(
            label: '拿去讲即兴题',
            onPressed: () {
              if (context.mounted) context.push('/topics');
            },
          ),
        ),
      );
    } catch (_) {
      // 测评失败不影响打卡
    }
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
        final discard = await confirmDiscardRecording(context);
        // 丢弃：删半成品文件（修复泄漏）再离开
        if (discard && mounted && _session != null) {
          _ticker.stop();
          await _session!.discard();
          if (context.mounted) Navigator.pop(context);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            materials.valueOrNull == null
                ? widget.materialId
                : materialById(materials.valueOrNull!, widget.materialId).title,
          ),
          actions: [
            IconButton(
              icon: AppIcon(AppIcons.textDecrease),
              tooltip: '减小字号',
              onPressed: () => _bumpFontSize(-2),
            ),
            IconButton(
              icon: AppIcon(AppIcons.textIncrease),
              tooltip: '增大字号',
              onPressed: () => _bumpFontSize(2),
            ),
            IconButton(
              icon: AppIcon(AppIcons.history),
              onPressed: () => context.push('/history/${widget.materialId}'),
            ),
          ],
        ),
        body: materials.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('加载失败: $e')),
          data: (all) {
            final m = materialById(all, widget.materialId);
            return Column(
              children: [
                Expanded(
                  // 手动拖动时暂停自动滚（可取消 Timer，防竞态）
                  child: Listener(
                    onPointerDown: (_) => _onDragStart(),
                    onPointerUp: (_) => _onDragEnd(),
                    child: SingleChildScrollView(
                      controller: _scroll,
                      physics: const ClampingScrollPhysics(),
                      padding: const EdgeInsets.all(24),
                      // RepaintBoundary：计时 setState 不再触发全文重绘（录音中每秒一次）
                      child: RepaintBoundary(
                        child: Text(
                          m.annotated,
                          style: TextStyle(
                            fontSize: _fontSize,
                            height: 2.0,
                          ), // 用户可调读速字号，非刻度
                        ),
                      ),
                    ),
                  ),
                ),
                // 滚速拉杆（对数刻度，锚定人的读速）
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          const Text('慢'),
                          Expanded(
                            child: Slider(
                              value: _speedT,
                              // 无 divisions：刻度点密集是视觉噪音（audit P2-5），连续平滑
                              onChanged: (v) {
                                setState(() => _speedT = v);
                                _saveSpeed(v);
                              },
                            ),
                          ),
                          const Text('快'),
                        ],
                      ),
                      Text(
                        '${_linesPerMin.round()} 行/分 · 正常读速的 ${(_linesPerMin / normalLinesPerMin).toStringAsFixed(1)} 倍',
                        style: AppTypography.caption.copyWith(
                          color: Theme.of(context).hintColor,
                        ),
                      ),
                    ],
                  ),
                ),
                // 状态行 + 回到顶部按钮：固定高度容器，防止条件 UI 改变布局
                // 反馈回滚动判定造成闪屏（按钮插入→视口变矮→max 变大→判未到底→
                // 按钮移除→视口变高→又判到底，每帧抖动）
                SizedBox(
                  height: 56,
                  child: Column(
                    children: [
                      Text(
                        // 录音状态优先于到底提示（短篇素材 maxScrollExtent==0 曾把时长挤掉）
                        recording
                            ? (paused
                                  ? '已暂停 ${session!.elapsed().inSeconds}s'
                                  : '录音中 ${session!.elapsed().inSeconds}s')
                            : _reachedEnd
                            ? '已读到底部'
                            : '准备就绪',
                        style: AppTypography.body.copyWith(
                          color: recording && !paused
                              ? AppColors.dangerText
                              : Theme.of(context).hintColor,
                        ),
                      ),
                      if (!recording && _reachedEnd)
                        TextButton(
                          onPressed: () {
                            _scroll.jumpTo(0);
                            setState(() => _reachedEnd = false);
                          },
                          child: const Text('回到顶部'),
                        ),
                    ],
                  ),
                ),
                // 控制条：固定高度盒（钮 72 + gap 4 + 标签 ~17 + 余量 = 100），
                // 修 v0.5.0 裁切 bug：92px 盒装不下 93px 内容，idle 态被裁不可见
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: SizedBox(
                    height: 100,
                    child: AnimatedSwitcher(
                      duration: motionOf(context),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      // 共享轴：旧件往左滑出+淡、新件从右滑入+淡（同轴运动，无缩放跳变）
                      transitionBuilder: (child, anim) {
                        final isIn =
                            child.key == const ValueKey('recording-bar');
                        final slide = Tween<Offset>(
                          begin: isIn
                              ? const Offset(0.12, 0)
                              : const Offset(-0.12, 0),
                          end: Offset.zero,
                        ).animate(anim);
                        return FadeTransition(
                          opacity: anim,
                          child: SlideTransition(position: slide, child: child),
                        );
                      },
                      // 默认 layoutBuilder（Center 收 children）即可满足共享轴；
                      // 自定义 Stack+Positioned.fill 组合曾把 idle 态整个吞掉（真机+测试双复现）
                      child: recording
                          ? Row(
                              key: const ValueKey('recording-bar'),
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                                CircleButton(
                                  icon: AppIcons.stop,
                                  label: '结束',
                                  background: AppColors.danger,
                                  foreground: Colors.white,
                                  onPressed: _toggleRecord,
                                ),
                                CircleButton(
                                  icon: paused ? AppIcons.play : AppIcons.pause,
                                  label: paused ? '继续' : '暂停',
                                  background: AppColors.desk,
                                  foreground: AppColors.ink,
                                  onPressed: _togglePause,
                                ),
                              ],
                            )
                          : Center(
                              key: const ValueKey('idle-bar'),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    CircleAvatar(
                                      radius: 36,
                                      backgroundColor: AppColors.primary,
                                      child: IconButton(
                                        icon: AppIcon(AppIcons.mic, size: 34),
                                        color: Colors.white,
                                        onPressed: _toggleRecord,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '开始录音',
                                      style: AppTypography.meta.copyWith(
                                        color: Theme.of(context).hintColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _saveSpeed(double t) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_speedKey, t);
  }
}
