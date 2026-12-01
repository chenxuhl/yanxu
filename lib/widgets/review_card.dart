import 'package:flutter/material.dart';

import '../services/siliconflow.dart';
import 'app_colors.dart';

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
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.assessment_outlined,
                size: 18, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 6),
            const Text('AI 评审',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            const Spacer(),
            // 分数标尺图例：1-10 的含义一句话讲清
            Text('9-10 洞察级 · 6-8 扎实 · 3-5 平庸 · 1-2 偏题',
                style: TextStyle(
                    fontSize: 10, color: Theme.of(context).hintColor)),
          ]),
          const SizedBox(height: 12),
          for (final dim in dimNames) ...[
            Row(children: [
              Expanded(child: Text(dim, style: const TextStyle(fontSize: 13))),
              Text('${review.scores[dim]}/10',
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.scoreOf(context, review.scores[dim]!.toDouble()))),
            ]),
              ...(review.comments[dim] != null
                  ? [
                      Text(review.comments[dim]!,
                          style: TextStyle(
                              fontSize: 12,
                              color: Theme.of(context).hintColor)),
                    ]
                  : []),
              const SizedBox(height: 8),
            ],
          // A2：vs 上次涨跌行（previous null 即首次练，整段不渲染）
          if (previous != null) ...[
            const Divider(height: 4),
            const SizedBox(height: 8),
            const Text('vs 上次',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            for (final dim in dimNames)
              _DeltaRow(
                dim: dim,
                now: review.scores[dim] ?? 0,
                was: previous!.scores[dim] ?? 0,
              ),
            const SizedBox(height: 8),
          ],
          if (review.suggestions.isNotEmpty) ...[
            const Divider(height: 4),
            const SizedBox(height: 8),
            const Text('改进建议',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            for (final s in review.suggestions)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('· ', style: TextStyle(
                      fontSize: 12, color: Theme.of(context).colorScheme.primary)),
                  Expanded(
                      child: Text(s, style: const TextStyle(fontSize: 12))),
                ]),
              ),
          ],
          if (transcript != null && transcript!.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Divider(height: 4),
            const SizedBox(height: 8),
            const Text('你的阐述（转写）',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            // A：语速指标行（有录音时长才算得出）
            if (speechRateOf(transcript!, durationSec ?? 0) != null) ...[
              Row(children: [
                Icon(Icons.speed,
                    size: 14, color: Theme.of(context).hintColor),
                const SizedBox(width: 4),
                Text('语速 ${speechRateOf(transcript!, durationSec ?? 0)} 字/分（正常口语 180-240）',
                    style: TextStyle(
                        fontSize: 11.5, color: Theme.of(context).hintColor)),
              ]),
              const SizedBox(height: 6),
            ],
            // B：内联标注高亮（quote 逐字命中才高亮，否则整段普通文本）
            Builder(builder: (context) {
              final segments =
                  splitByHighlights(transcript!, review.highlights);
              return SelectableText.rich(
                TextSpan(
                    style: const TextStyle(fontSize: 12, height: 1.6),
                    children: [
                      for (final (text, h) in segments)
                        TextSpan(
                          text: text,
                          style: h == null
                              ? null
                              : TextStyle(
                                  backgroundColor: h.type == 'good'
                                      ? const Color(0x333D8B5F)
                                      : const Color(0x33B0432F),
                                  decoration: h.type == 'fix'
                                      ? TextDecoration.underline
                                      : null,
                                  decorationColor: const Color(0xFFB0432F),
                                ),
                        ),
                    ]),
              );
            }),
            // 标注明细：note / 改写逐条列出（quote 未命中原文的也在此兜底展示）
            for (final h in review.highlights) ...[
              const SizedBox(height: 6),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(h.type == 'good' ? '✓ ' : '✎ ',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: h.type == 'good'
                            ? AppColors.good
                            : AppColors.danger)),
                Expanded(
                    child: Text(
                        '${h.note ?? (h.type == 'good' ? '亮点句' : '待改句')}${h.rewrite != null ? ' → 改写：${h.rewrite}' : ''}',
                        style: TextStyle(
                            fontSize: 11.5,
                            color: Theme.of(context).hintColor))),
              ]),
            ],
          ],
        ]),
      ),
    );
  }

}

/// 单维涨跌行：仅显示差值（新维度无上次时显示「新增维度」）。
class _DeltaRow extends StatelessWidget {
  final String dim;
  final int now;
  final int was;
  const _DeltaRow({required this.dim, required this.now, required this.was});

  @override
  Widget build(BuildContext context) {
    final delta = now - was;
    final textStyle = TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: colorOf(context, delta));
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Row(children: [
        Expanded(child: Text(dim, style: const TextStyle(fontSize: 12))),
        if (was > 0) ...[
          Text('上次 $was',
              style: const TextStyle(fontSize: 11, color: AppColors.hint)),
          const SizedBox(width: 8),
          Text(label(delta), style: textStyle),
        ] else
          const Text('新增', style: TextStyle(fontSize: 11, color: AppColors.hint)),
      ]),
    );
  }

  static String label(int delta) =>
      delta > 0 ? '+$delta' : (delta < 0 ? '$delta' : '持平');

  static Color colorOf(BuildContext context, int delta) {
    if (delta > 0) return AppColors.good;
    if (delta < 0) return AppColors.danger;
    return AppColors.hint;
  }
}
