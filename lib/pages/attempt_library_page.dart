import 'package:flutter/material.dart';

import '../widgets/app_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/challenge_stats.dart';
import '../data/db.dart';
import '../data/providers.dart';
import '../data/recording_list.dart';
import '../data/topics.dart' show Topic;
import '../widgets/show_err.dart';
import '../widgets/app_colors.dart';
import '../widgets/app_typography.dart';

/// 挑战录音库：全部即兴尝试总览 + 进步概览（次数/时长/打卡/评分趋势）。
/// 行点击进该话题的挑战历史；播放走全 app 唯一声源 RecordingListController。
/// 长按进入多选：批量删除 / 批量导出（对齐跟读全部录音页交互）。
class AttemptLibraryPage extends ConsumerStatefulWidget {
  const AttemptLibraryPage({super.key});

  @override
  ConsumerState<AttemptLibraryPage> createState() => _AttemptLibraryPageState();
}

class _AttemptLibraryPageState extends ConsumerState<AttemptLibraryPage> {
  bool _selectMode = false;
  final Set<int> _selected = {};

  void _exitSelect() => setState(() {
    _selectMode = false;
    _selected.clear();
  });

  Future<void> _batchDelete(AppDb db, List<SpeechAttempt> rows) async {
    final list = rows.where((a) => _selected.contains(a.id)).toList();
    if (list.isEmpty) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('删除 ${list.length} 条挑战记录'),
        content: const Text('录音文件将一并删除，不可恢复。确定吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final (done, fail) = await ref
        .read(recordingListProvider.notifier)
        .deleteAttempts(db, list);
    if (!mounted) return;
    _exitSelect();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(fail > 0 ? '已删除 $done 条，$fail 条失败' : '已删除 $done 条挑战记录'),
      ),
    );
  }

  Future<void> _batchShare(List<SpeechAttempt> rows) async {
    final list = rows.where((a) => _selected.contains(a.id)).toList();
    if (list.isEmpty) return;
    try {
      final (_, fail) = await ref
          .read(recordingListProvider.notifier)
          .shareAttempts(list);
      if (!mounted) return;
      _exitSelect();
      if (fail > 0) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$fail 个文件不存在，已跳过')));
      }
    } catch (e) {
      if (mounted) showErr(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final attemptsAsync = ref.watch(allAttemptsProvider);
    final playingId = ref.watch(recordingListProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(_selectMode ? '已选 ${_selected.length} 项' : '挑战录音库'),
        leading: _selectMode
            ? IconButton(icon: AppIcon(AppIcons.close), onPressed: _exitSelect)
            : null,
        actions: [
          if (_selectMode)
            IconButton(
              icon: AppIcon(
                _selected.length == (attemptsAsync.valueOrNull?.length ?? 0)
                    ? AppIcons.square
                    : AppIcons.checkSquare,
              ),
              tooltip: '全选/取消',
              onPressed: () => setState(() {
                final rows =
                    attemptsAsync.valueOrNull ?? const <SpeechAttempt>[];
                if (_selected.length == rows.length) {
                  _selected.clear();
                } else {
                  _selected.addAll(rows.map((a) => a.id));
                }
              }),
            ),
        ],
      ),
      body: attemptsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('加载失败: $e')),
        data: (rows) {
          if (rows.isEmpty) {
            return Center(
              child: _EmptyHint(icon: AppIcons.mic, text: '还没有挑战记录'),
            );
          }
          final topics = ref.watch(allTopicsProvider).valueOrNull;
          final progress = ref.watch(practiceProgressProvider).valueOrNull;
          final stats = challengeStats(rows);
          return Column(
            children: [
              // 多选模式隐藏总览卡，腾出选区可视高度
              if (!_selectMode) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                  child: _ProgressCard(
                    stats: stats,
                    streak: progress?.streakDays ?? 0,
                  ),
                ),
                const SizedBox(height: 4),
              ],
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: rows.length,
                  itemBuilder: (_, i) {
                    final a = rows[i];
                    final topic = topics
                        ?.where((t) => t.id == a.topicId)
                        .firstOrNull;
                    if (_selectMode) {
                      return CheckboxListTile(
                        value: _selected.contains(a.id),
                        onChanged: (_) => setState(
                          () => _selected.contains(a.id)
                              ? _selected.remove(a.id)
                              : _selected.add(a.id),
                        ),
                        secondary: AppIcon(
                          a.id == playingId
                              ? AppIcons.waveform
                              : AppIcons.playCircle,
                          color: a.id == playingId ? AppColors.danger : null,
                        ),
                        title: Text(
                          topic?.title ?? a.topicId,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.listTitle,
                        ),
                        subtitle: Text(
                          '${a.createdAt.month}月${a.createdAt.day}日 · ${a.durationSec} 秒',
                        ),
                        controlAffinity: ListTileControlAffinity.leading,
                      );
                    }
                    return _AttemptTile(
                      attempt: a,
                      playing: a.id == playingId,
                      topic: topic,
                      onLongPress: () => setState(() {
                        _selectMode = true;
                        _selected.add(a.id);
                      }),
                    );
                  },
                ),
              ),
              // 多选操作栏
              if (_selectMode)
                SafeArea(
                  child: BottomAppBar(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        TextButton.icon(
                          onPressed: _selected.isEmpty
                              ? null
                              : () => _batchShare(rows),
                          icon: AppIcon(AppIcons.share),
                          label: const Text('导出'),
                        ),
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.danger,
                          ),
                          onPressed: _selected.isEmpty
                              ? null
                              : () => _batchDelete(ref.read(dbProvider), rows),
                          icon: AppIcon(AppIcons.trash),
                          label: const Text('删除'),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// 进步概览卡：四格指标 + 评分趋势一行（数字衬线化，360dp 不溢出）。
class _ProgressCard extends StatelessWidget {
  final ChallengeStats stats;
  final int streak;
  const _ProgressCard({required this.stats, required this.streak});

  @override
  Widget build(BuildContext context) {
    final hint = Theme.of(context).hintColor;
    final delta = stats.recentDelta;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Column(
          children: [
            Row(
              children: [
                for (final (v, label) in [
                  ('${stats.totalAttempts}', '总挑战'),
                  ('${stats.weekAttempts}', '本周挑战'),
                  // streak 口径＝练习连续非打卡（GLOSSARY 进度卡）
                  ('$streak 天', '连续练习'),
                  (stats.avgScore?.toStringAsFixed(1) ?? '—', '平均分'),
                ]) ...[
                  Expanded(
                    child: Column(
                      children: [
                        Text(v, style: AppTypography.serifDisplay),
                        const SizedBox(height: 2),
                        Text(
                          label,
                          style: AppTypography.caption.copyWith(color: hint),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
            if (delta != null) ...[
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AppIcon(
                    delta >= 0 ? AppIcons.trendingUp : AppIcons.trendingDown,
                    size: 14,
                    color: delta >= 0
                        ? AppColors.good
                        : Theme.of(context).colorScheme.error,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    delta >= 0
                        ? '最近 5 次比之前高 ${delta.abs().toStringAsFixed(1)} 分，在进步'
                        : '最近 5 次比之前低 ${delta.abs().toStringAsFixed(1)} 分，稳住',
                    style: AppTypography.meta.copyWith(
                      color: delta >= 0
                          ? AppColors.goodText
                          : Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 单条尝试：播放 + 话题名 + 分数徽标，点行进话题历史；长按进入多选。
class _AttemptTile extends ConsumerWidget {
  final SpeechAttempt attempt;
  final bool playing;
  final Topic? topic;
  final VoidCallback? onLongPress;
  const _AttemptTile({
    required this.attempt,
    required this.playing,
    required this.topic,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = attempt;
    final score = attemptOverallScore(a);
    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: ListTile(
        leading: IconButton(
          icon: AppIcon(
            playing ? AppIcons.waveform : AppIcons.playCircle,
            color: playing ? AppColors.danger : null,
          ),
          onPressed: () async {
            try {
              await ref
                  .read(recordingListProvider.notifier)
                  .togglePlay(a.id, a.filePath);
            } catch (e) {
              if (context.mounted) showErr(context, e);
            }
          },
        ),
        title: Text(
          topic?.title ?? a.topicId,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.listTitle,
        ),
        subtitle: Text(
          '${a.createdAt.month}月${a.createdAt.day}日 · ${a.durationSec} 秒',
          style: AppTypography.meta.copyWith(
            color: Theme.of(context).hintColor,
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // audit R4：状态是信息不是元数据，出列做徽章
            if (a.transcript == null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.warn.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '待转写',
                  style: AppTypography.caption.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppColors.warnText,
                  ),
                ),
              ),
            if (score != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.scoreOf(
                    context,
                    score,
                  ).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  score.toStringAsFixed(1),
                  style: AppTypography.meta.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppColors.scoreOf(context, score),
                  ),
                ),
              ),
            AppIcon(AppIcons.chevronRight, size: 18),
          ],
        ),
        onTap: () => context.push('/topic-history/${a.topicId}'),
        onLongPress: onLongPress,
      ),
    );
  }
}

/// 空态统一件（与话题历史页同款）。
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
