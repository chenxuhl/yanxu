import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/challenge_stats.dart';
import '../data/db.dart';
import '../data/providers.dart';
import '../data/recording_list.dart';
import '../data/topics.dart' show Topic;
import '../widgets/show_err.dart';

/// 挑战录音库：全部即兴尝试总览 + 进步概览（次数/时长/打卡/评分趋势）。
/// 行点击进该话题的挑战历史；播放走全 app 唯一声源 RecordingListController。
class AttemptLibraryPage extends ConsumerWidget {
  const AttemptLibraryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final attemptsAsync = ref.watch(allAttemptsProvider);
    final playingId = ref.watch(recordingListProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('挑战录音库')),
      body: attemptsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('加载失败: $e')),
        data: (rows) {
          if (rows.isEmpty) {
            return const Center(child: Text('还没有挑战记录，去练第一题吧'));
          }
          final topics = ref.watch(topicsProvider).valueOrNull;
          final streak =
              ref.watch(homeStatsProvider).valueOrNull?.streak ?? 0;
          final stats = challengeStats(rows);
          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              _ProgressCard(stats: stats, streak: streak),
              const SizedBox(height: 4),
              for (final a in rows)
                _AttemptTile(
                  attempt: a,
                  playing: a.id == playingId,
                  topic: topics?.where((t) => t.id == a.topicId).firstOrNull,
                ),
            ],
          );
        },
      ),
    );
  }
}

/// 进步概览卡：四格指标 + 评分趋势一行。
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
        child: Column(children: [
          Row(children: [
            for (final (v, label) in [
              ('${stats.totalAttempts}', '总挑战'),
              ('${(stats.totalSec / 60).round()}', '累计分钟'),
              ('$streak 天', '连续打卡'),
              (stats.avgScore?.toStringAsFixed(1) ?? '—', '平均分'),
            ]) ...[
              Expanded(
                child: Column(children: [
                  Text(v,
                      style: const TextStyle(
                          fontSize: 20, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(label,
                      style: TextStyle(fontSize: 11, color: hint)),
                ]),
              ),
            ]
          ]),
          if (delta != null) ...[
            const SizedBox(height: 10),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(delta >= 0 ? Icons.trending_up : Icons.trending_down,
                  size: 14,
                  color: delta >= 0
                      ? const Color(0xFF3D8B5F)
                      : Theme.of(context).colorScheme.error),
              const SizedBox(width: 4),
              Text(
                delta >= 0
                    ? '最近 5 次比之前高 ${delta.abs().toStringAsFixed(1)} 分，在进步'
                    : '最近 5 次比之前低 ${delta.abs().toStringAsFixed(1)} 分，稳住',
                style: TextStyle(
                    fontSize: 12,
                    color: delta >= 0
                        ? const Color(0xFF3D8B5F)
                        : Theme.of(context).colorScheme.error),
              ),
            ]),
          ],
        ]),
      ),
    );
  }
}

/// 单条尝试：播放 + 话题名 + 分数徽标，点行进话题历史。
class _AttemptTile extends ConsumerWidget {
  final SpeechAttempt attempt;
  final bool playing;
  final Topic? topic;
  const _AttemptTile({
    required this.attempt,
    required this.playing,
    required this.topic,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = attempt;
    final score = attemptOverallScore(a);
    return Card(
      margin: const EdgeInsets.only(top: 8),
      child: ListTile(
        leading: IconButton(
          icon: Icon(
              playing ? Icons.graphic_eq : Icons.play_circle_outline,
              color: playing ? Colors.red : null),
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
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          '${a.createdAt.month}月${a.createdAt.day}日 · ${a.durationSec} 秒'
          '${a.transcript == null ? ' · 待转写' : ''}',
          style: TextStyle(
              fontSize: 12, color: Theme.of(context).hintColor),
        ),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          if (score != null)
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: _scoreColor(context, score).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                score.toStringAsFixed(1),
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _scoreColor(context, score)),
              ),
            ),
          const Icon(Icons.chevron_right, size: 18),
        ]),
        onTap: () => context.push('/topic-history/${a.topicId}'),
      ),
    );
  }

  Color _scoreColor(BuildContext context, double score) {
    if (score >= 8) return const Color(0xFF3D8B5F);
    if (score >= 5) return const Color(0xFFD9912F);
    return Theme.of(context).colorScheme.error;
  }
}
