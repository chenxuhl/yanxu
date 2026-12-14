import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import '../widgets/app_icons.dart';

import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/db.dart';
import '../data/materials.dart' show materialById, materialsProvider;
import '../data/providers.dart';
import '../widgets/app_colors.dart';
import '../widgets/app_typography.dart';
import '../data/topics.dart';
import '../services/attempt_pipeline.dart';
import '../services/fluency_meter.dart';
import '../services/prescription.dart' show weaknessFocusText;
import '../services/siliconflow.dart';
import '../data/recording_session.dart'
    show recordingFileName, RecordingSession, StopFailPolicy;
import '../widgets/circle_button.dart'
    show confirmDiscardRecording, CircleButton;
import '../widgets/review_card.dart';
import '../widgets/show_err.dart';
import '../data/recording_list.dart' show recordingListProvider;
import '../widgets/motion.dart';

/// 即兴挑战会话页：题面 → 限时录音 → 自动转写 → AI 评审 → 报告。
/// 状态机：idle → recording ⇄ paused → saving → transcribing → reviewing
///         → done | failed(<阶段>)
/// drill432（GLOSSARY「重复讲」Q19）：同题连讲三轮限时递减 4/3/2 分钟，
/// 只评审最后一轮；每轮录音即测流畅度入库（metrics）。
/// 会话页路由参数（router extra）：4/3/2 标记 + 处方带来的短板文字（#30）。
/// 自选题入口（话题列表/实测/排练）不传 weaknessText → 页面按当前板块
/// 从 v2 短板清单取第一条，仍无回退板块通用文案；无 extra 时全默认。
class TopicSessionArgs {
  final bool drill432;
  final String? weaknessText;
  const TopicSessionArgs({this.drill432 = false, this.weaknessText});
}

class TopicSessionPage extends ConsumerStatefulWidget {
  final String topicId;
  final bool drill432;

  /// 处方带来的该板块短板文字（#30 / ADR-0003）：null 时页面按当前板块
  /// 从 v2 短板清单取第一条，仍无才回退板块通用文案（#27）。
  final String? weaknessText;
  const TopicSessionPage({
    super.key,
    required this.topicId,
    this.drill432 = false,
    this.weaknessText,
  });

  @override
  ConsumerState<TopicSessionPage> createState() => _TopicSessionPageState();
}

enum _Stage {
  idle,
  recording,
  paused,
  saving,
  transcribing,
  reviewing,
  done,
  failed,
}

class _TopicSessionPageState extends ConsumerState<TopicSessionPage>
    with SingleTickerProviderStateMixin {
  final _player = AudioPlayer();
  _Stage _stage = _Stage.idle;
  String? _failStage; // failed 时标注断在哪步
  RecordingSession? _session; // 录音状态全权归 RecordingSession（候选1：时长公式唯一）
  List<double?>? _lastAmp; // 停止后待写的振幅样本（追问轮 metrics 延后落库用）
  String? _path;
  Timer? _ticker;
  int? _attemptId;
  String? _transcript;
  ReviewResult? _review;
  ReviewResult? _previous; // A2：本次评审对比的上次，done 态涨跌行
  int? _durationSec; // 本次录音秒数（评审卡语速行）
  bool _noKey = false;

  // 4/3/2 重复讲（Q19）：轮次与每轮限时
  int _round = 0; // 0-based
  static const _drillSecs = [240, 180, 120];

  int get _limitSec => widget.drill432
      ? _drillSecs[_round]
      : (_inFollowup ? 60 : (_topicLimitSec ?? 180));
  int? _topicLimitSec; // 非 drill 模式的题目时限（build 时回填）

  // 追问模式（GLOSSARY「应变力」真测量）：评审后可被追问一轮，只评应变力
  bool _inFollowup = false;
  String? _followupQ; // 追问问题
  String? _origTranscript; // 原陈述转写（追问评审上下文）

  // 练前目标：选中的结构模板（④restyle 后平铺在准备单里，无收起态）
  String? _template;

  // 思路卡（GLOSSARY）：脑袋空空的脚手架——按需生成，按题缓存（prefs），
  // 只给起头方向不写成段（防照念）；缓存键 ideas_<topicId>。
  bool _ideasExpanded = false;
  bool _ideasLoading = false;
  List<IdeaAngle>? _ideas;

  static const _templates = <String, List<String>>{
    'PREP': ['观点', '理由', '例子', '重申'],
    '正反合': ['正方', '反方', '平衡点'],
    '时间轴': ['过去', '现在', '未来'],
    'STAR': ['情境', '任务', '行动', '结果'],
  };

  @override
  void dispose() {
    _ticker?.cancel();
    _uiTicker?.cancel();
    _session?.dispose();
    _player.dispose();
    super.dispose();
  }

  Duration get _elapsed => _session?.elapsed() ?? Duration.zero;

  String _fmt(Duration d) =>
      '${(d.inMinutes % 60).toString().padLeft(2, '0')}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  Topic? _topicOf(List<Topic> all) => findTopic(all, widget.topicId);

  /// 思路卡加载：先读按题缓存，无则调 LLM 生成并落缓存。
  Future<void> _loadIdeas() async {
    if (_ideasLoading) return;
    setState(() => _ideasLoading = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('ideas_${widget.topicId}');
      if (raw != null) {
        try {
          final list = [
            for (final e in jsonDecode(raw) as List)
              IdeaAngle.fromJson(e as Map<String, dynamic>),
          ];
          if (!mounted) return;
          setState(() {
            _ideas = list;
            _ideasExpanded = true;
            _ideasLoading = false;
          });
          return;
        } catch (_) {
          // 坏缓存（结构变了/损坏）：删掉重新生成，否则每次读都炸永远修不好
          await prefs.remove('ideas_${widget.topicId}');
        }
      }
      final key = await siliconflowKey();
      if (key == null || key.isEmpty) {
        if (!mounted) return;
        setState(() => _ideasLoading = false);
        showErr(context, Exception('思路卡需要 API key，请先到设置页填写'));
        return;
      }
      final topics = await ref.read(allTopicsProvider.future);
      final topic = _topicOf(topics);
      final ideas = await SiliconFlowIdeas(key).generate(
        title: topic?.title ?? widget.topicId,
        category: topic?.category ?? '',
      );
      await prefs.setString(
        'ideas_${widget.topicId}',
        jsonEncode([for (final i in ideas) i.toJson()]),
      );
      if (!mounted) return;
      setState(() {
        _ideas = ideas;
        _ideasExpanded = true;
        _ideasLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _ideasLoading = false);
      showErr(context, e);
    }
  }

  Timer? _uiTicker;

  Future<void> _startRecording() async {
    final dir = await getApplicationDocumentsDirectory();
    final session = RecordingSession(
      clock: ref.read(clockProvider),
      path: p.join(
        dir.path,
        recordingFileName('topic_${widget.topicId}', DateTime.now()),
      ),
    );
    // 采样开关留在调用点（测试环境关——Timer.periodic 挂死 pumpAndSettle）
    final ok = await session.start(
      collectAmplitude: ref.read(ampSamplingProvider),
    );
    if (!ok) {
      await session.dispose();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('未授予录音权限，请在系统设置中开启')));
      }
      return;
    }
    _session = session;
    _path = session.path;
    setState(() {
      _stage = _Stage.recording;
    });
    // 每秒驱动倒计时；归零自动停止（不再只停在 00:00——UI 承诺必须兑现）
    _uiTicker?.cancel();
    _uiTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {});
      if (_stage == _Stage.recording && _limitSec - _elapsed.inSeconds <= 0) {
        _stop(); // 静默自动停，复用全路径
      }
    });
  }

  Future<void> _togglePause() async {
    if (_stage == _Stage.recording) {
      await _session?.pause();
      setState(() => _stage = _Stage.paused);
    } else if (_stage == _Stage.paused) {
      await _session?.resume();
      setState(() => _stage = _Stage.recording);
    }
  }

  /// 停止（手动或倒计时归零），进入保存与评审管线。
  Future<void> _stop() async {
    final session = _session;
    if (session == null) return;
    if (_stage != _Stage.recording && _stage != _Stage.paused) return;
    _uiTicker?.cancel();
    // keep 策略（GLOSSARY 资产优先）：stop 失败文件仍保留，入库后可补跑
    final (dur, ok) = await session.stop(onFail: StopFailPolicy.keep);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('录音器异常，已尽量保留录音')));
    }
    _lastAmp = session.drainAmplitudeSamples();
    final sec = dur.inSeconds;
    final minSec = _inFollowup ? 20 : 30;
    if (sec < minSec) {
      // 不足最短时长：删半成品，不入库
      await session.discard();
      _session = null;
      setState(() => _stage = _Stage.idle);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('不足 $minSec 秒，未保存')));
      }
      return;
    }
    setState(() => _stage = _Stage.saving);
    _durationSec = sec; // 评审卡语速行用
    // 先入库（资产优先），再跑转写评审
    final db = ref.read(dbProvider);
    _attemptId = await db.addAttempt(widget.topicId, p.basename(_path!), sec);
    // 流畅度即测即存（v0.12 Q20）：录音停止就算，不等评审
    try {
      final stats = fluencyFromAmplitude(_lastAmp ?? const []);
      await db.updateAttemptMetrics(_attemptId!, jsonEncode(stats.toJson()));
    } catch (_) {
      // 测量失败不阻塞评审管线
    }
    ref.invalidate(dbAttemptsProvider); // metrics 变了：画像/进度/计数随失效点级联重算
    // 4/3/2 重复讲（Q19）：非末轮 → 3 秒缓冲自动开下一轮；只评审最后一轮
    if (widget.drill432 && _round < 2) {
      final finished = _round + 1;
      setState(() {
        _round++;
        _stage = _Stage.idle;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('第 $finished 轮完成，歇 3 秒开始第 ${finished + 1} 轮')),
        );
      }
      Future.delayed(const Duration(seconds: 3), () {
        if (mounted && _stage == _Stage.idle) _startRecording();
      });
      return;
    }
    // 追问轮（应变力）：转写→追问评审，不走常规管线
    if (_inFollowup) {
      await _runFollowupPipeline();
      return;
    }
    await _runPipeline();
  }

  /// 转写 → 评审管线；重试时跳过已完成的阶段。
  /// 管线委托 AttemptPipeline（转写→评审→回填唯一实现）。
  Future<void> _runPipeline() async {
    final attempt = await _currentAttempt();
    if (attempt == null) return; // 页面已不留状态，无从续跑
    final topics = await ref.read(allTopicsProvider.future);
    final topic = _topicOf(topics);
    // 管线构造（key/路径）集中 providers 层（候选5）；缺 key 走 outcome.missingKey
    final outcome = await ref
        .read(attemptPipelineProvider.future)
        .then(
          (p) => p.run(
            attempt,
            title: topic?.title ?? widget.topicId,
            category: topic?.category ?? '',
            weaknesses:
                ref.read(weaknessProfileV2Provider).valueOrNull ?? const [],
            // 练前目标（GLOSSARY Q4-B）：选了结构模板即为目标，喂进评审做目标-反馈对齐
            goal: _template == null
                ? null
                : '$_template（${_templates[_template]!.join('→')}）',
          ),
        );
    if (!mounted) return;
    if (outcome.missingKey) {
      _noKey = true;
      setState(() {
        _stage = _Stage.failed;
        _failStage = 'key';
      });
      return;
    }
    if (outcome.ok) {
      _review = outcome.review;
      _previous = outcome.previous;
      _transcript ??= attempt.transcript;
      // 新评审入库 → 画像缓存戳失效（下次打开画像页重算）；
      // 总览/历史 provider 在栈下页面仍存活，必须手动失效（v0.7.1 病修）
      // 新评审入库：派生缓存（画像/短板/历史/总览）随 dbAttempts 级联刷新（候选2）
      ref.invalidate(dbAttemptsProvider);
      HapticFeedback.mediumImpact(); // 评审出炉的完成反馈
      setState(() => _stage = _Stage.done);
    } else {
      _noKey = false;
      setState(() {
        _stage = _Stage.failed;
        _failStage = outcome.failedAt == AttemptStage.transcribing
            ? 'transcribe'
            : 'review';
      });
      showErr(
        context,
        Exception(
          outcome.failedAt == AttemptStage.transcribing
              ? '转写失败（可能没录到声音），返回重录'
              : '评审失败，可稍后重试',
        ),
      );
    }
  }

  /// 从库里取本 attemptId 的当前行（管线跳过已完成阶段的依据）。
  Future<SpeechAttempt?> _currentAttempt() async {
    if (_attemptId == null) return null;
    final rows = await ref.read(dbProvider).attemptsOf(widget.topicId);
    for (final r in rows) {
      if (r.id == _attemptId) return r;
    }
    return null;
  }

  /// 追问轮管线（GLOSSARY「追问」）：骨架已收进 AttemptPipeline.runFollowup
  /// （候选3）；页面只剩状态映射与 metrics 补写。
  Future<void> _runFollowupPipeline() async {
    final topics = await ref.read(allTopicsProvider.future);
    final topic = _topicOf(topics);
    setState(() => _stage = _Stage.transcribing);
    final fileName = p.basename(_path!);
    final outcome = await ref
        .read(attemptPipelineProvider.future)
        .then(
          (pipeline) => pipeline.runFollowup(
            topicId: widget.topicId,
            filePath: fileName,
            category: topic?.category ?? '',
            question: _followupQ ?? '',
            originalTranscript: _origTranscript ?? '',
            durationSec: _durationSec ?? 0, // 追问轮时长即上一段陈述时长（与旧口径一致）
            onStage: (stage) {
              if (mounted) {
                setState(() {
                  _stage = stage == AttemptStage.transcribing
                      ? _Stage.transcribing
                      : _Stage.reviewing;
                });
              }
            },
          ),
        );
    if (!mounted) return;
    if (outcome.missingKey) {
      _noKey = true;
      setState(() {
        _stage = _Stage.failed;
        _failStage = 'key';
      });
      return;
    }
    if (outcome.ok) {
      // 流畅度也记（追问回答同是即兴口语，喂表达流畅角）
      try {
        final stats = fluencyFromAmplitude(_lastAmp ?? const []);
        await ref
            .read(dbProvider)
            .updateAttemptMetrics(
              outcome.attemptId!,
              jsonEncode(stats.toJson()),
            );
      } catch (_) {}
      ref.invalidate(dbAttemptsProvider); // 派生缓存级联（候选2）
      setState(() {
        _review = outcome.review;
        _transcript = outcome.transcript;
        _stage = _Stage.done;
      });
      HapticFeedback.mediumImpact();
    } else {
      _noKey = false;
      setState(() {
        _stage = _Stage.failed;
        _failStage = outcome.failedAt == AttemptStage.transcribing
            ? 'transcribe'
            : 'review';
      });
      showErr(context, Exception('追问评审失败，可稍后重试'));
    }
  }

  /// 进入追问模式：生成刁钻追问（评审 done 态按钮触发）。
  Future<void> _startFollowup() async {
    final key = await siliconflowKey();
    if (key == null || key.isEmpty) {
      showErr(context, Exception('未配置 API key，请先到设置页填写'));
      return;
    }
    setState(() => _stage = _Stage.reviewing); // 生成中复用 spinner 态
    try {
      final topics = await ref.read(allTopicsProvider.future);
      final topic = _topicOf(topics);
      final q = await SiliconFlowFollowup(key).generate(
        title: topic?.title ?? widget.topicId,
        category: topic?.category ?? '',
        transcript: _transcript ?? '',
      );
      if (!mounted) return;
      setState(() {
        _origTranscript = _transcript; // 追问评审要引用原陈述
        _inFollowup = true;
        _followupQ = q;
        _stage = _Stage.idle;
        _review = null;
        _previous = null;
        _transcript = null;
        _attemptId = null;
        _path = null;
        _durationSec = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _stage = _Stage.done);
      showErr(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final topicAsync = ref.watch(topicByIdProvider(widget.topicId));
    // 评审等待保护（IDEAS ①轮方案 A）：保存/转写/评审中拦住返回，
    // 中途退出丢了报告且用户不知可去历史补看；录音/暂停仍走丢弃确认。
    final busy =
        _stage == _Stage.saving ||
        _stage == _Stage.transcribing ||
        _stage == _Stage.reviewing;
    return PopScope(
      canPop: !busy && _stage != _Stage.recording && _stage != _Stage.paused,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (busy) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('转写评审中，别走开，马上好；完成后可自由离开')),
          );
          return;
        }
        final discard = await confirmDiscardRecording(context);
        if (discard && mounted) {
          _uiTicker?.cancel();
          await _session?.discard();
          _session = null;
          if (context.mounted) Navigator.pop(context);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            widget.drill432
                ? '重复讲 4/3/2'
                : topicAsync.valueOrNull?.category == kRehearsalCategory
                ? '真实排练'
                : '即兴挑战',
          ),
        ),
        body: topicAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('题库加载失败: $e')),
          data: (topic) {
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
    _topicLimitSec = topic.timeLimitSec;
    final limit = _limitSec;
    final remain = limit - _elapsed.inSeconds;
    final inRecording = _stage == _Stage.recording || _stage == _Stage.paused;
    // ④restyle：正常 idle =「练前准备单」构图；追问 idle 走原构图（追问卡置顶）
    if (_stage == _Stage.idle && !_inFollowup) {
      return _buildIdleBody(context, topic);
    }
    return Column(
      children: [
        // 题面
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                topic.category,
                style: Theme.of(context).textTheme.labelSmall,
              ),
              if (widget.drill432) ...[
                const SizedBox(height: 6),
                _drillBadge(),
              ],
              const SizedBox(height: 4),
              Text(topic.title, style: AppTypography.serifLead),
              // 追问卡（应变力真测量）：问题置顶展示
              if (_inFollowup && _followupQ != null) ...[
                const SizedBox(height: 10),
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        AppIcon(
                          AppIcons.quiz,
                          size: 18,
                          color: context.palette.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _followupQ!,
                            style: AppTypography.listTitle.copyWith(
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '接住它 · 60 秒 · 只评应变力',
                  style: AppTypography.caption.copyWith(
                    color: context.palette.hint,
                  ),
                ),
              ],
              if (topic.hint != null && topic.hint!.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  '切入角度：${topic.hint}',
                  style: AppTypography.meta.copyWith(
                    color: Theme.of(context).hintColor,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 8),
        // 录音中：构思卡缩为当前模板一行提示
        if (inRecording && _template != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              '$_template: ${_templates[_template]!.join(' → ')}',
              style: AppTypography.caption.copyWith(
                color: Theme.of(context).hintColor,
              ),
            ),
          ),
        // 倒计时/进度
        Expanded(
          // audit R1：计时器簇贴向底部录音钮，消中部死带；结果态仍居中
          child: _stage == _Stage.done || _stage == _Stage.failed
              ? Center(child: _buildResult(context, topic))
              : Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // idle 大计时器预告（audit P1-1：中部空洞锚点）——
                        // 灰化衬线钟摆展示本期限时，正式录音时同位置变墨绿倒计时
                        if (_stage == _Stage.idle) ...[
                          Text(
                            _fmt(Duration(seconds: _limitSec)),
                            style: AppTypography.timer.copyWith(
                              // audit R2：idle 唯一主体用 cardBorder 画 1.2:1 隐身，换 hint 可读但不抢
                              color: context.palette.hint,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _inFollowup ? '接住它 · 准备好就按下录音' : '准备好就按下录音',
                            style: AppTypography.body.copyWith(
                              color: Theme.of(context).hintColor,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _inFollowup
                                ? '限时 60 秒 · 只评应变力 · 到点自动保存'
                                : '限时 ${_limitSec ~/ 60} 分钟 · 到点自动保存评审',
                            style: AppTypography.caption.copyWith(
                              color: context.palette.hint,
                            ),
                          ),
                        ] else ...[
                          Text(
                            _stageSubtitle(),
                            style: AppTypography.body.copyWith(
                              color: Theme.of(context).hintColor,
                            ),
                          ),
                          const SizedBox(height: 8),
                          if (inRecording)
                            // 最后 10 秒：红色 + 字号逐级放大 + 轻微脉冲，压迫感拉满
                            AnimatedScale(
                              scale: remain <= 10 ? 1.3 : 1.0,
                              duration: motionOf(context, base: 300),
                              curve: Curves.easeOutCubic,
                              child: AnimatedDefaultTextStyle(
                                duration: motionOf(context, base: 300),
                                style: AppTypography.timer.copyWith(
                                  // 基准 56（衬线），进入最后 10 秒整体放大（AnimatedScale 承担）
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                  color: remain <= 10
                                      ? context.palette.danger
                                      : Theme.of(context).colorScheme.primary,
                                ),
                                child: Text(
                                  _fmt(
                                    Duration(seconds: remain.clamp(0, limit)),
                                  ),
                                ),
                              ),
                            ),
                          if (inRecording)
                            Text(
                              '已录 ${_fmt(_elapsed)}',
                              style: AppTypography.meta.copyWith(
                                color: Theme.of(context).hintColor,
                              ),
                            ),
                          if (_stage == _Stage.saving ||
                              _stage == _Stage.transcribing ||
                              _stage == _Stage.reviewing) ...[
                            const CircularProgressIndicator(),
                            const SizedBox(height: 12),
                            // 等待期可回放刚录的音频（音频已落盘，干等是体验空洞）
                            if (_attemptId != null)
                              TextButton.icon(
                                icon: AppIcon(AppIcons.playCircle, size: 18),
                                label: const Text(
                                  '回放本段录音',
                                  style: AppTypography.body,
                                ),
                                onPressed: () async {
                                  try {
                                    await ref
                                        .read(recordingListProvider.notifier)
                                        .togglePlay(
                                          _attemptId!,
                                          p.basename(_path!),
                                        );
                                  } catch (e) {
                                    if (context.mounted) showErr(context, e);
                                  }
                                },
                              ),
                          ],
                        ],
                      ],
                    ),
                  ),
                ),
        ),
        // 控制条
        if (inRecording)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                CircleButton(
                  icon: AppIcons.stop,
                  label: '结束',
                  background: context.palette.danger,
                  foreground: Colors.white,
                  onPressed: _stop,
                ),
                CircleButton(
                  icon: _stage == _Stage.paused
                      ? AppIcons.play
                      : AppIcons.pause,
                  label: _stage == _Stage.paused ? '继续' : '暂停',
                  background: context.palette.desk,
                  foreground: context.palette.ink,
                  onPressed: _togglePause,
                ),
              ],
            ),
          )
        else if (_stage == _Stage.idle)
          // 只剩追问 idle 会走到这（正常 idle 已整体交给准备单构图）
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: _micButton(),
          ),
      ],
    );
  }

  /// idle 态的历史入口：练过才显示，卡片式直达该话题的挑战历史页。
  Widget _buildHistoryEntry(BuildContext context, Topic topic) {
    final counts =
        ref.watch(attemptCountsProvider).valueOrNull ?? const <String, int>{};
    final n = counts[topic.id] ?? 0;
    if (n == 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
      child: Card(
        margin: EdgeInsets.zero,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => context.push('/topic-history/${topic.id}'),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                AppIcon(
                  AppIcons.history,
                  size: 18,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '已练 $n 次 · 点击查看本话题挑战记录',
                    style: AppTypography.body,
                  ),
                ),
                AppIcon(AppIcons.chevronRight, size: 18),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// ④restyle（IDEAS ④ audit 拍板）：idle = 一张「练前准备单」——
  /// 练什么（题目/切入角度）、怎么练（结构模板 chips 平铺，退役「点开看看」）、
  /// 检查什么（本次重点：处方短板优先，#30）；动作区（预告计时器 + mic）贴底不变。
  /// 真实排练（GLOSSARY）：模板/画像重点不适用，中段换听众三问。
  Widget _buildIdleBody(BuildContext context, Topic topic) {
    final rehearsal = topic.category == kRehearsalCategory;
    // 本次重点（#27 / #30 / ADR-0003）：处方的短板字段优先；自选题/实测
    // 入口未带 weaknessText 时按当前板块从 v2 短板清单取第一条；仍无
    // 回退板块通用文案；无标签题且无短板 → 不渲染该行（空态）。
    final weaknesses = ref.watch(weaknessProfileV2Provider).valueOrNull;
    final focusText = weaknessFocusText(
      weaknessText: widget.weaknessText,
      weaknesses: weaknesses,
      dim: topic.primaryDim,
    );
    return Column(
      children: [
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
            child: Column(
              children: [
                Card(
                  margin: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          topic.category,
                          style: AppTypography.meta.copyWith(
                            color: context.palette.hint,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(topic.title, style: AppTypography.serifLead),
                        if (topic.hint != null && topic.hint!.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              '切入角度：${topic.hint}',
                              style: AppTypography.meta.copyWith(
                                color: context.palette.hint,
                              ),
                            ),
                          ),
                        if (widget.drill432) ...[
                          const SizedBox(height: 8),
                          _drillBadge(),
                        ],
                        const Divider(height: 24),
                        // 思路卡（GLOSSARY）：脑袋空空的脚手架——讲前只给起头方向
                        _ideaBlock(context),
                        const SizedBox(height: 12),
                        if (rehearsal) ...[
                          Text(
                            '听众最想听到',
                            style: AppTypography.body.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text('① 你的主张，一句话能复述', style: AppTypography.meta),
                          const SizedBox(height: 4),
                          Text('② 要听众做什么决定或行动', style: AppTypography.meta),
                          const SizedBox(height: 4),
                          Text('③ 支撑主张的关键依据', style: AppTypography.meta),
                        ] else ...[
                          Text(
                            '练前目标 · 结构模板',
                            style: AppTypography.body.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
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
                          const SizedBox(height: 8),
                          Text(
                            _template == null
                                ? '选一个结构，评审会对照检查你用得怎么样'
                                : '$_template：${_templates[_template]!.join(' → ')}',
                            style: AppTypography.meta.copyWith(
                              color: context.palette.hint,
                            ),
                          ),
                        ],
                        if (!rehearsal && focusText != null) ...[
                          const Divider(height: 24),
                          Row(
                            children: [
                              AppIcon(
                                AppIcons.target,
                                size: 15,
                                color: context.palette.primary,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  '本次重点：$focusText',
                                  style: AppTypography.meta,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                // idle 且练过：给历史录音入口（否则退出重进后录音「消失」）
                _buildHistoryEntry(context, topic),
              ],
            ),
          ),
        ),
        Expanded(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // audit P1-1/R2：灰化衬线预告计时器，正式录音时同位变墨绿倒计时
                  Text(
                    _fmt(Duration(seconds: _limitSec)),
                    style: AppTypography.timer.copyWith(
                      color: context.palette.hint,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '准备好就按下录音',
                    style: AppTypography.body.copyWith(
                      color: Theme.of(context).hintColor,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '限时 ${_limitSec ~/ 60} 分钟 · 到点自动保存评审',
                    style: AppTypography.caption.copyWith(
                      color: context.palette.hint,
                    ),
                  ),
                  const SizedBox(height: 20),
                  _micButton(),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// 思路卡区块：默认收起为按钮，展开后列 3 条起头角度。
  Widget _ideaBlock(BuildContext context) {
    if (!_ideasExpanded) {
      return Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          icon: _ideasLoading
              ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : AppIcon(
                  AppIcons.lightbulb,
                  size: 15,
                  color: context.palette.primary,
                ),
          label: Text(
            _ideasLoading ? '生成思路中…' : '脑袋空空？看思路',
            style: AppTypography.meta,
          ),
          onPressed: _ideasLoading ? null : _loadIdeas,
        ),
      );
    }
    final ideas = _ideas ?? const <IdeaAngle>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              '起头思路',
              style: AppTypography.body.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(width: 6),
            Text(
              '不是给你背的，帮你起头',
              style: AppTypography.caption.copyWith(
                color: context.palette.hint,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (final idea in ideas)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: context.palette.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    idea.angle,
                    style: AppTypography.meta.copyWith(
                      fontWeight: FontWeight.w600,
                      color: context.palette.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        idea.thesis,
                        style: AppTypography.meta.copyWith(height: 1.4),
                      ),
                      Text(
                        '例：${idea.example}',
                        style: AppTypography.meta.copyWith(
                          color: context.palette.hint,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  /// 重复讲轮次徽标（准备单与题面两处共用）。
  Widget _drillBadge() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: context.palette.primary.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(
      '重复讲 4/3/2 · 第 ${_round + 1}/3 轮 · ${_drillSecs[_round] ~/ 60} 分钟',
      style: AppTypography.meta.copyWith(
        fontWeight: FontWeight.w600,
        color: context.palette.primary,
      ),
    ),
  );

  /// idle mic 钮（正常 idle 与追问 idle 两处共用）；
  /// audit P1-3：与跟读页 mic 同款带 label（同类控件行为一致）。
  Widget _micButton() => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      CircleAvatar(
        radius: 36,
        backgroundColor: context.palette.primary,
        child: IconButton(
          icon: AppIcon(AppIcons.mic, size: 34),
          color: Colors.white,
          onPressed: _startRecording,
        ),
      ),
      const SizedBox(height: 8),
      Text(
        '开始录音 · 到点自动停',
        style: AppTypography.caption.copyWith(color: context.palette.hint),
      ),
    ],
  );

  String _stageSubtitle() {
    switch (_stage) {
      // idle 不可达：正常 idle 走准备单构图，追问 idle 走预告计时器分支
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
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcon(
            AppIcons.errorOutline,
            size: 48,
            color: Theme.of(context).colorScheme.error,
          ),
          const SizedBox(height: 12),
          Text(
            _noKey ? '未配置 API key，本次录音已保存' : '处理中断：$_failStage',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            alignment: WrapAlignment.center,
            children: [
              if (_noKey)
                FilledButton.tonalIcon(
                  icon: AppIcon(AppIcons.sliders),
                  label: const Text('去设置'),
                  onPressed: () => context.push('/settings'),
                ),
              FilledButton.icon(
                icon: AppIcon(AppIcons.cycle),
                label: const Text('重试'),
                onPressed: _runPipeline,
              ),
              TextButton(
                onPressed: () =>
                    context.push('/topic-history/${widget.topicId}'),
                child: const Text('查看历史'),
              ),
            ],
          ),
        ],
      );
    }
    // done：评审卡
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          if (_inFollowup)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                '追问回答 · 只评应变力',
                style: AppTypography.caption.copyWith(
                  color: context.palette.hint,
                ),
              ),
            ),
          _review == null
              ? const SizedBox.shrink()
              : ReviewCard(
                  review: _review!,
                  transcript: _transcript,
                  previous: _previous,
                  durationSec: _durationSec,
                ),
          const SizedBox(height: 12),
          Text(
            '以上录音与转写已保存',
            style: AppTypography.caption.copyWith(
              color: Theme.of(context).hintColor,
            ),
          ),
          const SizedBox(height: 8),
          // 同题表达进化（Phase 1a）：本次评审给定的单一目标，带着它再讲一遍
          if (_review?.focus != null) ...[
            Text(
              '下次目标：${_review!.focus!.nextGoal}',
              textAlign: TextAlign.center,
              style: AppTypography.body.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              '带着它再讲一遍，评审会对照检查',
              style: AppTypography.caption.copyWith(
                color: Theme.of(context).hintColor,
              ),
            ),
            const SizedBox(height: 8),
          ],
          Wrap(
            spacing: 12,
            alignment: WrapAlignment.center,
            children: [
              FilledButton.icon(
                icon: AppIcon(AppIcons.replay),
                label: Text(_review?.focus != null ? '带着目标再讲' : '再练一次'),
                // 直达录音态（高频路径少一次点击）
                onPressed: () {
                  setState(() {
                    _stage = _Stage.idle;
                    _transcript = null;
                    _review = null;
                    _previous = null;
                    _durationSec = null;
                    _attemptId = null;
                    _template = null;
                    _round = 0; // 4/3/2 从头再来
                    _inFollowup = false;
                    _followupQ = null;
                    _origTranscript = null;
                  });
                  _startRecording();
                },
              ),
              // 追问（应变力真测量）：原陈述还在就能追问，追问轮可连环追问
              if (_origTranscript != null)
                TextButton.icon(
                  icon: AppIcon(AppIcons.quiz, size: 18),
                  label: Text(_inFollowup ? '再追问一轮' : '追问一轮'),
                  onPressed: _startFollowup,
                ),
              TextButton(
                onPressed: () =>
                    context.push('/topic-history/${widget.topicId}'),
                child: const Text('查看历史'),
              ),
            ],
          ),
          // 短板闭环：评审出炉后按画像给下一步（追问轮不加，自有连环回路）
          if (!_inFollowup) _buildNextCard(context),
        ],
      ),
    );
  }

  /// 「接下来」卡（GLOSSARY 处方）：画像说了算出下一题，排除刚练的本题。
  Widget _buildNextCard(BuildContext context) {
    final rx = ref.watch(nextPrescriptionProvider(widget.topicId)).valueOrNull;
    final t = rx?.topic;
    final mats = ref.watch(materialsProvider).valueOrNull ?? const [];
    final readM = rx?.readMaterialId == null
        ? null
        : materialById(mats, rx!.readMaterialId!);
    if (rx == null || (t == null && readM == null)) {
      return const SizedBox.shrink();
    }
    final title = readM?.title ?? t!.title;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  AppIcon(
                    AppIcons.checkCircle,
                    size: 14,
                    color: context.palette.primary,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '接下来 · 按你的画像',
                    style: AppTypography.caption.copyWith(
                      color: context.palette.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  if (rx.due)
                    Container(
                      margin: const EdgeInsets.only(right: 6),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: context.palette.warn.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '到期重练',
                        style: AppTypography.caption.copyWith(
                          fontWeight: FontWeight.w600,
                          color: context.palette.warnText,
                        ),
                      ),
                    ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: context.palette.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      rx.drill432 ? '重复讲 4/3/2' : rx.dim,
                      style: AppTypography.caption.copyWith(
                        fontWeight: FontWeight.w600,
                        color: context.palette.primary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              Text(
                '练前重点：${rx.displayFocus}',
                style: AppTypography.caption.copyWith(
                  color: context.palette.hint,
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => readM != null
                      ? context.push('/read/${readM.id}')
                      : context.push(
                          '/topic-session/${t!.id}',
                          extra: TopicSessionArgs(
                            drill432: rx.drill432,
                            weaknessText: rx.weaknessText,
                          ),
                        ),
                  child: Text(
                    readM != null ? '去跟读' : (rx.drill432 ? '开始重复讲' : '开始练习'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
