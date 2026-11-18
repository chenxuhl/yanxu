import 'package:flutter/material.dart';

import '../services/siliconflow.dart';

/// 评审结果卡：四维分数行 + 建议列表。会话页 done 态与历史页共用。
class ReviewCard extends StatelessWidget {
  final ReviewResult review;
  final String? transcript;

  const ReviewCard({super.key, required this.review, this.transcript});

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
                      color: _scoreColor(context, review.scores[dim]!))),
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
            Text(transcript!, style: const TextStyle(fontSize: 12, height: 1.6)),
          ],
        ]),
      ),
    );
  }

  Color _scoreColor(BuildContext context, int score) {
    if (score >= 8) return const Color(0xFF3D8B5F);
    if (score >= 5) return const Color(0xFFD9912F);
    return Theme.of(context).colorScheme.error;
  }
}

