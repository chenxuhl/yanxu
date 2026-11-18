import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../data/providers.dart';
import '../data/topics.dart';
import '../services/siliconflow.dart';
import '../data/recording_session.dart' show recordingFileName;
import 'topic_history_page.dart' show ReviewCard;

/// 即兴挑战会话页：题面 → 限时录音 → 自动转写 → AI 评审 → 报告。
/// 状态机：idle → recording ⇄ paused → saving → transcribing → reviewing
///         → done | failed(<阶段>)
class TopicSessionPage extends ConsumerStatefulWidget {
  final String topicId;
  const TopicSessionPage({super.key, required this.topicId});

  @override
  ConsumerState<TopicSessionPage> createState() => _TopicSessionPageState();
}

enum _Stage { idle, recording, paused, saving, transcribing, reviewing, done, failed }

class _TopicSessionPageState extends ConsumerState<TopicSessionPage>
    with SingleTickerProviderStateMixin {
  final _recorder = AudioRecorder();
  final _player = AudioPlayer();
  _Stage _stage = _Stage.idle;
  String? _failStage; // failed 时标注断在哪步
  Duration _accumulated = Duration.zero;
  DateTime? _segStart;
  String? _path;
  Timer? _ticker;
  int? _attemptId;
  String? _transcript;
  ReviewResult? _review;
  bool _noKey = false;

  // 构思提示卡
  String? _template; // 选中的结构模板
  bool _hintExpanded = false;

  static const _templates = <String, List<String>>{
    'PREP': ['观点', '理由', '例子', '重申'],
    '正反合': ['正方', '反方', '平衡点'],
    '时间轴': ['过去', '现在', '未来'],
    'STAR': ['情境', '任务', '行动', '结果'],
  };

  @override
  void dispose() {
    _ticker?.cancel();
    _recorder.dispose();
    _player.dispose();
    super.dispose();
  }

  Duration get _elapsed => _accumulated +
      ((_segStart != null && _stage == _Stage.recording)
          ? _now().difference(_segStart!)
          : Duration.zero);

  /// 注入时钟：生产=墙钟，测试=假钟（时长核算可测的前提，同 reader 的 clockProvider）。
  DateTime _now() => ref.read(clockProvider)();

  String _fmt(Duration d) =>
      '${(d.inMinutes % 60).toString().padLeft(2, '0')}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  Topic? _topicOf(List<Topic> all) {
    for (final t in all) {
      if (t.id == widget.topicId) return t;
    }
    return null;
  }

  Timer? _uiTicker;

  Future<void> _startRecording() async {
    final dir = await getApplicationDocumentsDirectory();
    _path = p.join(dir.path,
        recordingFileName('topic_${widget.topicId}', DateTime.now()));
    if (!await _recorder.hasPermission()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('未授予录音权限，请在系统设置中开启')));
      }
      return;
    }
    await _recorder.start(
        const RecordConfig(
            encoder: AudioEncoder.aacLc,
            sampleRate: 44100,
            numChannels: 1,
            bitRate: 64000),
        path: _path!);
    _accumulated = Duration.zero;
    _segStart = _now();
    setState(() {
      _stage = _Stage.recording;
      _hintExpanded = false;
    });
    // 每秒驱动倒计时；归零自动停止（不再只停在 00:00——UI 承诺必须兑现）
    _uiTicker?.cancel();
    _uiTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {});
      final topic = _topicOf(ref.read(topicsProvider).valueOrNull ?? []);
      if (topic != null && _stage == _Stage.recording &&
          topic.timeLimitSec - _elapsed.inSeconds <= 0) {
        _stop(); // 静默自动停，复用全路径
      }
    });
  }

  Future<void> _togglePause() async {
    if (_stage == _Stage.recording) {
      _accumulated += _now().difference(_segStart!);
      _segStart = null;
      await _recorder.pause();
      setState(() => _stage = _Stage.paused);
    } else if (_stage == _Stage.paused) {
      await _recorder.resume();
      _segStart = _now();
      setState(() => _stage = _Stage.recording);
    }
  }

  /// 停止（手动或倒计时归零），进入保存与评审管线。
  Future<void> _stop() async {
    if (_stage != _Stage.recording && _stage != _Stage.paused) return;
    if (_segStart != null) {
      _accumulated += _now().difference(_segStart!);
      _segStart = null;
    }
    _uiTicker?.cancel();
    try {
      await _recorder.stop();
    } catch (e) {
      // stop 失败：录音器异常，但已计时长与半成品文件仍在——
      // 继续走保存（宁可入库后补跑，不让用户白录）
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('录音器异常：$e'.replaceFirst('Exception: ', ''))));
      }
    }
    final sec = _accumulated.inSeconds;
    if (sec < 30) {
      // 不足 30 秒：删半成品，不入库
      final f = File(_path!);
      if (await f.exists()) await f.delete();
      setState(() => _stage = _Stage.idle);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('不足 30 秒，未保存')));
      }
      return;
    }
    setState(() => _stage = _Stage.saving);
    // 先入库（资产优先），再跑转写评审
    final db = ref.read(dbProvider);
    _attemptId =
        await db.addAttempt(widget.topicId, p.basename(_path!), sec);
    ref.invalidate(homeStatsProvider);
    ref.invalidate(attemptCountsProvider);
    await _runPipeline();
  }

  /// 转写 → 评审管线；重试时跳过已完成的阶段。
  Future<void> _runPipeline() async {
    final db = ref.read(dbProvider);
    final key = await siliconflowKey();
    if (key == null || key.isEmpty) {
      _noKey = true;
      if (mounted) {
        setState(() {
          _stage = _Stage.failed;
          _failStage = 'key';
        });
      }
      return;
    }
    _noKey = false;
    try {
      if (_transcript == null) {
        if (mounted) setState(() => _stage = _Stage.transcribing);
        final t = SiliconFlowTranscript(key);
        _transcript = await t.transcribe(_path!);
        await db.updateAttemptTranscript(_attemptId!, _transcript!);
      }
      if (mounted) setState(() => _stage = _Stage.reviewing);
      final topics = ref.read(topicsProvider).valueOrNull ?? [];
      final topic = _topicOf(topics);
      final r = SiliconFlowReview(key);
      final result = await r.review(
          title: topic?.title ?? widget.topicId,
          category: topic?.category ?? '',
          transcript: _transcript!);
      // jsonEncode 序列化（手搓转义漏反斜杠/换行曾存出非法 JSON 成死局）
      await db.updateAttemptReview(
          _attemptId!,
          jsonEncode({
            'scores': result.scores,
            'comments': result.comments,
            'suggestions': result.suggestions,
          }));
      _review = result;
      if (mounted) setState(() => _stage = _Stage.done);
    } catch (e) {
      // 页面已离开也要让库落定，只是不再碰 UI
      if (mounted) {
        setState(() {
          _stage = _Stage.failed;
          _failStage = _transcript == null ? 'transcribe' : 'review';
        });
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('失败：$e'.replaceFirst('Exception: ', ''))));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final topicAsync = ref.watch(topicsProvider);
    return PopScope(
      canPop: _stage != _Stage.recording && _stage != _Stage.paused,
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
        if (ok == true && mounted) {
          _uiTicker?.cancel();
          try {
            await _recorder.stop();
          } catch (_) {}
          final f = File(_path!);
          if (await f.exists()) await f.delete();
          if (context.mounted) Navigator.pop(context);
        }
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('即兴挑战')),
        body: topicAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('题库加载失败: $e')),
          data: (all) {
            final topic = _topicOf(all);
            if (topic == null) {
              return const Center(child: Text('话题不存在'));
            }
            return _buildBody(context, topic);
          },
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, Topic topic) {
    final remain = topic.timeLimitSec - _elapsed.inSeconds;
    final inRecording = _stage == _Stage.recording || _stage == _Stage.paused;
    return Column(children: [
      // 题面
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(topic.category,
                style: Theme.of(context).textTheme.labelSmall),
            const SizedBox(height: 4),
            Text(topic.title,
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w700)),
            if (topic.hint != null && topic.hint!.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text('切入角度：${topic.hint}',
                  style: TextStyle(
                      fontSize: 12, color: Theme.of(context).hintColor)),
            ],
          ],
        ),
      ),
      const SizedBox(height: 8),
      if (!inRecording && _stage != _Stage.done && _stage != _Stage.failed)
        _buildHintCard(context, topic),
      // 录音中：构思卡缩为当前模板一行提示
      if (inRecording && _template != null)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Text('$_template: ${_templates[_template]!.join(' → ')}',
              style: TextStyle(
                  fontSize: 11, color: Theme.of(context).hintColor)),
        ),
      // 倒计时/进度
      Expanded(
        child: Center(
          child: _stage == _Stage.done || _stage == _Stage.failed
              ? _buildResult(context, topic)
              : Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(
                    _stageSubtitle(),
                    style: TextStyle(
                        fontSize: 13, color: Theme.of(context).hintColor),
                  ),
                  const SizedBox(height: 8),
                  if (inRecording)
                    // 最后 10 秒：红色 + 字号逐级放大 + 轻微脉冲，压迫感拉满
                    AnimatedScale(
                      scale: remain <= 10 ? 1.3 : 1.0,
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOutCubic,
                      child: AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 300),
                        style: TextStyle(
                          // 基准 56，进入最后 10 秒整体放大（AnimatedScale 承担）
                          fontSize: 56,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: remain <= 10
                              ? Colors.red
                              : Theme.of(context).colorScheme.primary,
                        ),
                        child: Text(
                            _fmt(Duration(seconds: remain.clamp(0, topic.timeLimitSec)))),
                      ),
                    ),
                  if (inRecording)
                    Text('已录 ${_fmt(_elapsed)}',
                        style: TextStyle(
                            fontSize: 12,
                            color: Theme.of(context).hintColor)),
                  if (_stage == _Stage.saving ||
                      _stage == _Stage.transcribing ||
                      _stage == _Stage.reviewing) ...[
                    const CircularProgressIndicator(),
                    const SizedBox(height: 12),
                  ],
                ]),
        ),
      ),
      // 控制条
      if (inRecording)
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _circle(context,
                  icon: Icons.stop,
                  label: '结束',
                  background: Colors.red,
                  foreground: Colors.white,
                  onPressed: _stop),
              _circle(context,
                  icon: _stage == _Stage.paused
                      ? Icons.play_arrow
                      : Icons.pause,
                  label: _stage == _Stage.paused ? '继续' : '暂停',
                  background:
                      Theme.of(context).colorScheme.secondaryContainer,
                  foreground:
                      Theme.of(context).colorScheme.onSecondaryContainer,
                  onPressed: _togglePause),
            ],
          ),
        )
      else if (_stage == _Stage.idle)
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: CircleAvatar(
            radius: 36,
            backgroundColor: Theme.of(context).colorScheme.primaryContainer,
            child: IconButton(
              icon: const Icon(Icons.mic, size: 34),
              color: Theme.of(context).colorScheme.onPrimaryContainer,
              onPressed: _startRecording,
            ),
          ),
        ),
    ]);
  }

  /// 构思提示卡：切入角度 + 结构模板 chips。
  Widget _buildHintCard(BuildContext context, Topic topic) {
    Widget card = Card(
      margin: const EdgeInsets.fromLTRB(24, 8, 24, 0),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: !_hintExpanded
            ? Row(children: [
                Icon(Icons.lightbulb_outline,
                    size: 16, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 6),
                Expanded(
                    child: Text(
                        '构思提示：选一个结构模板帮你组织语言（点开看看）',
                        style: TextStyle(
                            fontSize: 12,
                            color: Theme.of(context).hintColor))),
                if (_template != null)
                  Text(_template!,
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w600)),
              ])
            : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Text('结构模板',
                      style: TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w600)),
                  const Spacer(),
                  Text(
                    '选好开始，录音时可瞄一眼',
                    style:
                        TextStyle(fontSize: 11, color: Theme.of(context).hintColor),
                  ),
                ]),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final name in _templates.keys)
                      ChoiceChip(
                        label: Text(name),
                        selected: _template == name,
                        onSelected: (_) =>
                            setState(() => _template = name),
                      ),
                  ],
                ),
                if (_template != null) ...[
                  const SizedBox(height: 8),
                  Text(_templates[_template]!.join(' → '),
                      style: const TextStyle(fontSize: 12)),
                ],
              ]),
      ),
    );
    return GestureDetector(
      onTap: () => setState(() => _hintExpanded = !_hintExpanded),
          child: card,
    );
  }

  String _stageSubtitle() {
    switch (_stage) {
      case _Stage.idle:
        return '准备好就按下录音';
      case _Stage.recording:
        return '倒计时结束自动保存并评审';
      case _Stage.paused:
        return '已暂停';
      case _Stage.saving:
        return '保存中…';
      case _Stage.transcribing:
        return '转写中…';
      case _Stage.reviewing:
        return 'AI 评审中…';
      default:
        return '';
    }
  }

  Widget _buildResult(BuildContext context, Topic topic) {
    if (_stage == _Stage.failed) {
      return Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.error_outline,
            size: 48, color: Theme.of(context).colorScheme.error),
        const SizedBox(height: 12),
        Text(_noKey ? '未配置 API key，本次录音已保存' : '处理中断：$_failStage',
            style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 16),
        Wrap(spacing: 12, alignment: WrapAlignment.center, children: [
          if (_noKey)
            FilledButton.tonalIcon(
              icon: const Icon(Icons.settings),
              label: const Text('去设置'),
              onPressed: () => context.push('/settings'),
            ),
          FilledButton.icon(
            icon: const Icon(Icons.refresh),
            label: const Text('重试'),
            onPressed: _runPipeline,
          ),
          TextButton(
            onPressed: () =>
                context.push('/topic-history/${widget.topicId}'),
            child: const Text('查看历史'),
          ),
        ]),
      ]);
    }
    // done：评审卡
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(children: [
        _review == null
            ? const SizedBox.shrink()
            : ReviewCard(review: _review!, transcript: _transcript),
        const SizedBox(height: 12),
        Text('以上录音与转写已保存',
            style: TextStyle(
                fontSize: 11, color: Theme.of(context).hintColor)),
        const SizedBox(height: 8),
        Wrap(spacing: 12, alignment: WrapAlignment.center, children: [
          FilledButton.icon(
            icon: const Icon(Icons.replay),
            label: const Text('再练一次'),
            onPressed: () => setState(() {
              _stage = _Stage.idle;
              _transcript = null;
              _review = null;
              _attemptId = null;
              _template = null;
            }),
          ),
          TextButton(
            onPressed: () =>
                context.push('/topic-history/${widget.topicId}'),
            child: const Text('查看历史'),
          ),
        ]),
      ]),
    );
  }

  Widget _circle(BuildContext context,
      {required IconData icon,
      required String label,
      required Color background,
      required Color foreground,
      required VoidCallback onPressed}) {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      CircleAvatar(
        radius: 36,
        backgroundColor: background,
        child: IconButton(
          icon: Icon(icon, size: 34),
          color: foreground,
          onPressed: onPressed,
        ),
      ),
      const SizedBox(height: 4),
      Text(label, style: const TextStyle(fontSize: 12)),
    ]);
  }
}
