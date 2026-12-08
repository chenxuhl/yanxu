import 'package:flutter/material.dart';

import '../widgets/app_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/challenge_stats.dart' show attemptOverallScore;
import '../data/db.dart';
import '../data/providers.dart';
import '../widgets/app_colors.dart';
import '../widgets/app_typography.dart';

/// 实测页（GLOSSARY Q17/Q18）：面试模拟是检验水平的考试。
/// 成绩不进能力画像、不进处方，只在这里看趋势；题目仍可自由练。
class AssessmentPage extends ConsumerWidget {
  const AssessmentPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final topicsAsync = ref.watch(topicsProvider);
    final attempts =
        ref.watch(allAttemptsProvider).valueOrNull ?? const <SpeechAttempt>[];
    final ids =
        ref.watch(assessmentTopicIdsProvider).valueOrNull ?? const <String>{};
    final mine = [
      for (final a in attempts) if (ids.contains(a.topicId)) a
    ];
    final scores = [
      for (final a in mine) attemptOverallScore(a)
    ].whereType<double>().toList();
    final avg = scores.isEmpty
        ? null
        : scores.reduce((a, b) => a + b) / scores.length;

    return Scaffold(
      appBar: AppBar(title: const Text('实测（面试）')),
      body: topicsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('题库加载失败: $e')),
        data: (all) {
          final papers = [
            for (final t in all) if (t.category == '面试模拟') t
          ];
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('实测成绩（不进能力画像）',
                            style: AppTypography.caption
                                .copyWith(color: context.palette.hint)),
                        const SizedBox(height: 6),
                        // audit P1-4：空态文案式（原「—」孤行像未设计占位符）
                        avg == null
                            ? Text('完成第一次实测后，这里显示四角均分',
                                style: AppTypography.body
                                    .copyWith(color: context.palette.hint))
                            : Row(children: [
                                Text(avg.toStringAsFixed(1),
                                    style: AppTypography.serifDisplay
                                        .copyWith(color: context.palette.inkDeep)),
                                const SizedBox(width: 6),
                                Text('四角均分 · ${scores.length} 次',
                                    style: AppTypography.caption
                                        .copyWith(color: context.palette.hint)),
                              ]),
                      ]),
                ),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
                child: Text('以下是面试题库，想检验水平时来做一套',
                    style: AppTypography.caption.copyWith(color: context.palette.hint)),
              ),
              for (final t in papers)
                Card(
                  margin: const EdgeInsets.only(top: 8),
                  child: ListTile(
                    title: Text(t.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.listTitle),
                    subtitle: Text('${t.timeLimitSec ~/ 60} 分钟',
                        style: AppTypography.caption
                            .copyWith(color: context.palette.hint)),
                    trailing: AppIcon(AppIcons.chevronRight, size: 18),
                    onTap: () => context.push('/topic-session/${t.id}'),
                  ),
                ),
              if (papers.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: Text('题库中暂无面试题')),
                ),
            ],
          );
        },
      ),
    );
  }
}
