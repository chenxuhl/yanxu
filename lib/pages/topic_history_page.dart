import 'package:flutter/material.dart';

import '../widgets/app_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/db.dart';
import '../data/paths.dart' show resolveRecordingPath;
import '../data/providers.dart';
import '../widgets/app_colors.dart';
import '../data/recording_list.dart';
import '../data/topics.dart' show Topic;
import '../services/attempt_pipeline.dart';
import '../services/siliconflow.dart';
import '../widgets/review_card.dart';
import '../widgets/show_err.dart';
import '../widgets/app_typography.dart';

/// 即兴尝试历史：某话题的全部练习记录。播放走共享 RecordingListController
/// （唯一 AudioPlayer，此前本页私建播放器破坏「全 app 唯一声源」契约），
/// 补跑走 AttemptPipeline，列表数据 watch attemptsProvider。
class TopicHistoryPage extends ConsumerWidget {
  final String topicId;
  const TopicHistoryPage({super.key, required this.topicId});

  /// rows 按 id 倒序；第 i 行的上一次评审 = 更早（列表里更靠后）且 review 可解析的首条。
  ReviewResult? _previousOf(List<SpeechAttempt> rows, int i) {
    for (var j = i + 1; j < rows.length; j++) {
      final raw = rows[j].review;
      if (raw == null) continue;
      try {
        return parseReview(raw);
      } catch (_) {
        continue;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playingId = ref.watch(recordingListProvider);
    final attemptsAsync = ref.watch(attemptsProvider(topicId));
    return Scaffold(
      appBar: AppBar(title: const Text('挑战历史')),
      body: attemptsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('加载失败: $e')),
        data: (rows) {
          if (rows.isEmpty) {
            return _EmptyHint(icon: AppIcons.doc, text: '还没有练习记录');
          }
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: rows.length,
            itemBuilder: (_, i) => _AttemptRow(
              attempt: rows[i],
              playing: rows[i].id == playingId,
              topicId: topicId,
              previous: _previousOf(rows, i),
            ),
          );
        },
      ),
    );
  }
}

/// 单条尝试记录行：无状态 UI 壳，动作外置到 controller/pipeline。
class _AttemptRow extends ConsumerStatefulWidget {
  final SpeechAttempt attempt;
  final bool playing;
  final String topicId;
  final ReviewResult? previous; // A2：更早一条可解析评审，涨跌行用
  const _AttemptRow({
    required this.attempt,
    required this.playing,
    required this.topicId,
    this.previous,
  });

  @override
  ConsumerState<_AttemptRow> createState() => _AttemptRowState();
}

class _AttemptRowState extends ConsumerState<_AttemptRow> {
  String? _busyStage;

  ReviewResult? get _review {
    final raw = widget.attempt.review;
    if (raw == null) return null;
    try {
      return parseReview(raw);
    } catch (_) {
      return null;
    }
  }

  Future<void> _pipelineRun() async {
    setState(() => _busyStage = '处理中…');
    try {
      final key = await siliconflowKey();
      final topics = ref.read(allTopicsProvider).valueOrNull ?? const <Topic>[];
      final topic = topics.where((t) => t.id == widget.topicId).firstOrNull;
      final outcome =
          await AttemptPipeline(
            db: ref.read(dbProvider),
            apiKey: () => key ?? '',
            resolveAudioPath: resolveRecordingPath,
          ).run(
            widget.attempt,
            title: topic?.title ?? widget.topicId,
            category: topic?.category ?? '',
            weaknesses:
                ref.read(weaknessProfileProvider).valueOrNull ?? const [],
            onStage: (stage) {
              if (mounted) {
                setState(
                  () => _busyStage = stage == AttemptStage.transcribing
                      ? '转写中…'
                      : 'AI 评审中…',
                );
              }
            },
          );
      if (!mounted) return;
      if (outcome.missingKey) {
        showErr(context, Exception('未配置 API key，请先到设置页填写'));
      } else if (!outcome.ok) {
        showErr(
          context,
          Exception(
            outcome.failedAt == AttemptStage.transcribing
                ? '转写失败，可稍后重试'
                : '评审失败，可稍后重试',
          ),
        );
      }
      ref.invalidate(attemptsProvider(widget.topicId));
      ref.invalidate(allAttemptsProvider);
      if (outcome.ok) {
        ref.invalidate(weaknessProfileProvider);
        ref.invalidate(abilityProfileProvider);
      }
    } finally {
      if (mounted) setState(() => _busyStage = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.attempt;
    final review = _review;
    final speed = ref.watch(playbackSpeedProvider);
    return Column(
      key: ValueKey(a.id),
      children: [
        ListTile(
          leading: AppIcon(
            widget.playing ? AppIcons.waveform : AppIcons.playCircle,
            color: widget.playing ? AppColors.danger : null,
          ),
          title: Text(
            '${a.createdAt.month}月${a.createdAt.day}日 · ${a.durationSec} 秒',
          ),
          // 播放中：倍速 chip（1.0→1.5→2.0 循环，复盘自查提速）
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.playing)
                GestureDetector(
                  onTap: () =>
                      ref.read(recordingListProvider.notifier).cycleSpeed(),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${speed.toStringAsFixed(1)}x',
                      style: AppTypography.caption.copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ),
              IconButton(
                icon: AppIcon(widget.playing ? AppIcons.stop : AppIcons.play),
                onPressed: () async {
                  try {
                    await ref
                        .read(recordingListProvider.notifier)
                        .togglePlay(a.id, a.filePath, applySpeed: true);
                  } catch (e) {
                    if (context.mounted) showErr(context, e);
                  }
                },
              ),
            ],
          ),
        ),
        if (a.transcript == null)
          _actionBtn('补转写并评审', AppIcons.cloudUpload)
        // 评审缺失或解析失败（坏 JSON）都走补评审——死局入口堵死
        else if (a.review == null || review == null)
          _actionBtn('补评审', AppIcons.review)
        else
          ReviewCard(
            review: review,
            transcript: a.transcript,
            previous: widget.previous,
            durationSec: a.durationSec,
          ),
        if (_busyStage != null)
          Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 8),
                Text(_busyStage!, style: AppTypography.body),
              ],
            ),
          ),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _actionBtn(String label, IconDef icon) => Padding(
    padding: const EdgeInsets.only(left: 16),
    child: Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        icon: AppIcon(icon, size: 16),
        label: Text(label),
        onPressed: _busyStage == null ? _pipelineRun : null,
      ),
    ),
  );
}

/// 空态统一件：图标 + 衬线一句话 + 提示（此前裸 Text）。
class _EmptyHint extends StatelessWidget {
  final IconDef icon;
  final String text;
  const _EmptyHint({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcon(icon, size: 40, color: Theme.of(context).hintColor),
          const SizedBox(height: 12),
          Text(text, style: AppTypography.serifTitle),
        ],
      ),
    );
  }
}
