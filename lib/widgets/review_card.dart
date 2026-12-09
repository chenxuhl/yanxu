import 'package:flutter/material.dart';

import '../widgets/app_icons.dart';

import '../services/siliconflow.dart';
import 'app_colors.dart';
import 'app_typography.dart';

/// 评审结果卡：四维分数行 + 建议列表 + 转写内联标注。会话页 done 态与历史页共用。
class ReviewCard extends StatelessWidget {
  final ReviewResult review;
  final String? transcript;

  /// 同话题上一次评审：非空时渲染四维涨跌行（A2 对比）；首次练传 null 整段不渲染。
  final ReviewResult? previous;

  /// 录音秒数：有则显示语速指标行（转写字数 ÷ 分钟，本地算）。
  final int? durationSec;

  const ReviewCard({
    super.key,
    required this.review,
    this.transcript,
    this.previous,
    this.durationSec,
  });

  @override
  Widget build(BuildContext context) {
    final dimNames = review.scores.keys.toList();
    final hintStyle = AppTypography.caption.copyWith(
      color: Theme.of(context).hintColor,
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 标题行：衬线标题独立一行，图例 caption 收到次行（窄屏不挤）
            Row(
              children: [
                AppIcon(
                  AppIcons.bars,
                  size: 18,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 6),
                const Text('AI 评审', style: AppTypography.serifTitle),
              ],
            ),
            const SizedBox(height: 2),
            // 分数标尺图例：1-10 的含义一句话讲清
            Text('9-10 洞察级 · 6-8 扎实 · 3-5 平庸 · 1-2 偏题', style: hintStyle),
            const SizedBox(height: 12),
            for (final dim in dimNames) ...[
              Row(
                children: [
                  Expanded(child: Text(dim, style: AppTypography.body)),
                  Text(
                    '${review.scores[dim]}/10',
                    style: AppTypography.listTitle.copyWith(
                      color: context.palette.scoreOf(
                        review.scores[dim]!.toDouble(),
                      ),
                    ),
                  ),
                ],
              ),
              ...(review.comments[dim] != null
                  ? [
                      Text(
                        review.comments[dim]!,
                        style: AppTypography.body.copyWith(
                          color: Theme.of(context).hintColor,
                        ),
                      ),
                    ]
                  : []),
              const SizedBox(height: 8),
            ],
            // vs 上次涨跌（降噪定案：均分对比一行，不逐维列差——
            // 四行 ±1 闪烁是噪声，单维波动交给分数行自己说话）
            ..._vsPrevious(context),
            // 同题表达进化（Phase 1a）：上次给定的训练目标，本次对照检查
            if (previous?.focus != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppIcon(
                      AppIcons.target,
                      size: 14,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '上次目标：${previous!.focus!.nextGoal}',
                        style: AppTypography.meta.copyWith(
                          color: Theme.of(context).hintColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (review.suggestions.isNotEmpty) ...[
              const Divider(height: 4),
              const SizedBox(height: 8),
              Text(
                '改进建议',
                style: AppTypography.body.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              for (final s in review.suggestions)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '· ',
                        style: AppTypography.meta.copyWith(
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          s,
                          style: AppTypography.body.copyWith(height: 1.45),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
            // 示范回答（worked example）：讲后建标准——「什么是好」长这样
            if (review.modelAnswer != null) ...[
              const Divider(height: 4),
              const SizedBox(height: 8),
              Row(
                children: [
                  AppIcon(
                    AppIcons.sparkle,
                    size: 15,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: 6),
                  Text('如果这样讲', style: AppTypography.body),
                  const SizedBox(width: 6),
                  Text(
                    '不是让你背，是看它做到了什么',
                    style: AppTypography.caption.copyWith(
                      color: Theme.of(context).hintColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary
                      .withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  review.modelAnswer!.text,
                  style: AppTypography.body.copyWith(height: 1.5),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '好在哪：${review.modelAnswer!.why}',
                style: AppTypography.caption.copyWith(
                  color: Theme.of(context).hintColor,
                ),
              ),
            ],
            if (transcript != null && transcript!.isNotEmpty) ...[
              const SizedBox(height: 8),
              const Divider(height: 4),
              const SizedBox(height: 8),
              Text(
                '你的阐述（转写）',
                style: AppTypography.body.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              // A：语速指标行（有录音时长才算得出）
              if (speechRateOf(transcript!, durationSec ?? 0) != null) ...[
                Row(
                  children: [
                    AppIcon(
                      AppIcons.gauge,
                      size: 14,
                      color: Theme.of(context).hintColor,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '语速 ${speechRateOf(transcript!, durationSec ?? 0)} 字/分（正常口语 180-240）',
                      style: hintStyle,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
              ],
              // B：内联标注高亮（quote 逐字命中才高亮，否则整段普通文本）
              Builder(
                builder: (context) {
                  final segments = splitByHighlights(
                    transcript!,
                    review.highlights,
                  );
                  return SelectableText.rich(
                    TextSpan(
                      style: AppTypography.body.copyWith(height: 1.6),
                      children: [
                        for (final (text, h) in segments)
                          TextSpan(
                            text: text,
                            style: h == null
                                ? null
                                : TextStyle(
                                    backgroundColor: h.type == 'good'
                                        ? context.palette.good.withValues(
                                            alpha: 0.2,
                                          )
                                        : context.palette.danger.withValues(
                                            alpha: 0.2,
                                          ),
                                    decoration: h.type == 'fix'
                                        ? TextDecoration.underline
                                        : null,
                                    decorationColor: context.palette.danger,
                                  ),
                          ),
                      ],
                    ),
                  );
                },
              ),
              // 标注明细：note / 改写逐条列出（quote 未命中原文的也在此兜底展示）
              for (final h in review.highlights) ...[
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      h.type == 'good' ? '✓ ' : '✎ ',
                      style: AppTypography.meta.copyWith(
                        fontWeight: FontWeight.w600,
                        color: h.type == 'good'
                            ? context.palette.good
                            : context.palette.danger,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        '${h.note ?? (h.type == 'good' ? '亮点句' : '待改句')}${h.rewrite != null ? ' → 改写：${h.rewrite}' : ''}',
                        style: hintStyle,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  /// vs 上次均分对比行；任一侧无分数不渲染。
  List<Widget> _vsPrevious(BuildContext context) {
    final was = previous == null ? null : _avg(previous!);
    final now = _avg(review);
    if (was == null || now == null) return const [];
    final delta = now - was;
    return [
      const Divider(height: 4),
      const SizedBox(height: 8),
      const Text('vs 上次', style: AppTypography.body),
      const SizedBox(height: 4),
      Row(
        children: [
          const Expanded(child: Text('四维均分', style: AppTypography.body)),
          Text(
            '${was.toStringAsFixed(1)} → ${now.toStringAsFixed(1)}',
            style: AppTypography.caption.copyWith(
              color: Theme.of(context).hintColor,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            _deltaLabel(delta),
            style: AppTypography.body.copyWith(
              fontWeight: FontWeight.w600,
              color: _deltaColor(context, delta),
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
    ];
  }
}

/// 四维均分：各角分数均值；无分数返回 null（整段不渲染）。
double? _avg(ReviewResult r) {
  if (r.scores.isEmpty) return null;
  return r.scores.values.reduce((a, b) => a + b) / r.scores.length;
}

String _deltaLabel(double delta) => delta > 0
    ? '+${delta.toStringAsFixed(1)}'
    : (delta < 0 ? delta.toStringAsFixed(1) : '持平');

Color _deltaColor(BuildContext context, double delta) {
  if (delta > 0) return context.palette.goodText;
  if (delta < 0) return context.palette.dangerText;
  return context.palette.hint;
}
