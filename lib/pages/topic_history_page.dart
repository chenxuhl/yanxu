import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

import '../data/db.dart';
import '../data/paths.dart' show resolveRecordingPath;
import '../data/providers.dart';
import '../data/topics.dart';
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

/// 即兴尝试历史：某话题的全部练习记录，含录音回放与补转写/补评审。
class TopicHistoryPage extends ConsumerStatefulWidget {
  final String topicId;
  const TopicHistoryPage({super.key, required this.topicId});

  @override
  ConsumerState<TopicHistoryPage> createState() => _TopicHistoryPageState();
}

class _TopicHistoryPageState extends ConsumerState<TopicHistoryPage> {
  final _player = AudioPlayer();
  int? _playingId;
  String? _busyStage; // 补跑时的提示
  StreamSubscription? _sub;

  @override
  void initState() {
    super.initState();
    _sub = _player.playerStateStream.listen((s) {
      if (s.processingState == ProcessingState.completed && mounted) {
        setState(() => _playingId = null);
      }
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _player.dispose();
    super.dispose();
  }

  Future<void> _togglePlay(SpeechAttempt a) async {
    if (_playingId == a.id) {
      await _player.stop();
      if (mounted) setState(() => _playingId = null);
      return;
    }
    setState(() => _playingId = a.id);
    try {
      final path = await resolveRecordingPath(a.filePath);
      if (!await File(path).exists()) {
        throw Exception('文件不存在');
      }
      await _player.setFilePath(path);
      await _player.play();
    } catch (e) {
      if (mounted) {
        setState(() => _playingId = null);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('播放失败：$e'.replaceFirst('Exception: ', ''))));
      }
    }
  }

  /// 补转写（→自动接续评审）或补评审。失败仅提示不断流程。
  Future<void> _fill(SpeechAttempt a, {required bool alsoReview}) async {
    final key = await siliconflowKey();
    if (key == null || key.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('未配置 API key，请先到设置页填写')));
      }
      return;
    }
    final db = ref.read(dbProvider);
    // 口径修正：从题库查真实题面/类别（面试题必须走面试官四维，
    // 此前硬编码「即兴挑战」导致补评审与当场评审维度不同）
    final topic = _topicOf();
    String transcript = a.transcript ?? '';
    try {
      setState(() => _busyStage = '转写中…');
      if (a.transcript == null) {
        final path = await resolveRecordingPath(a.filePath);
        if (!await File(path).exists()) {
          throw Exception('音频文件不存在');
        }
        transcript =
            await SiliconFlowTranscript(key).transcribe(path);
        await db.updateAttemptTranscript(a.id, transcript);
      }
      if (alsoReview) {
        setState(() => _busyStage = '评审中…');
        final r = await SiliconFlowReview(key).review(
            title: topic?.title ?? widget.topicId,
            category: topic?.category ?? '',
            transcript: transcript);
        await db.updateAttemptReview(
            a.id,
            jsonEncode({
              'scores': r.scores,
              'comments': r.comments,
              'suggestions': r.suggestions,
            }));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('失败：$e'.replaceFirst('Exception: ', ''))));
      }
    } finally {
      if (mounted) setState(() => _busyStage = null);
    }
  }

  Topic? _topicOf() {
    final all = ref.read(topicsProvider).valueOrNull ?? [];
    for (final t in all) {
      if (t.id == widget.topicId) return t;
    }
    return null;
  }

  ReviewResult? _parse(String? raw) {
    if (raw == null) return null;
    try {
      return parseReview(raw);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final db = ref.watch(dbProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('挑战历史')),
      body: FutureBuilder(
        future: db.attemptsOf(widget.topicId),
        builder: (_, snap) {
          final rows = snap.data ?? [];
          if (rows.isEmpty) {
            return const Center(child: Text('还没有练习记录'));
          }
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: rows.length,
            itemBuilder: (_, i) {
              final a = rows[i];
              final playing = _playingId == a.id;
              final review = _parse(a.review);
              return Column(key: ValueKey(a.id), children: [
                ListTile(
                  leading: Icon(playing ? Icons.graphic_eq : Icons.play_circle_outline,
                      color: playing ? Colors.red : null),
                  title: Text('${a.createdAt.month}月${a.createdAt.day}日 · ${a.durationSec} 秒'),
                  trailing: IconButton(
                    icon: Icon(playing ? Icons.stop : Icons.play_arrow),
                    onPressed: () => _togglePlay(a),
                  ),
                ),
                if (a.transcript == null)
                  Padding(
                    padding: const EdgeInsets.only(left: 16),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        icon: const Icon(Icons.cloud_upload_outlined, size: 16),
                        label: const Text('补转写并评审'),
                        onPressed: _busyStage == null
                            ? () => _fill(a, alsoReview: true)
                            : null,
                      ),
                    ),
                  )
                // 评审缺失或解析失败（坏 JSON）都走补评审——死局入口堵死
                else if (a.review == null || review == null)
                  Padding(
                    padding: const EdgeInsets.only(left: 16),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        icon: const Icon(Icons.rate_review_outlined, size: 16),
                        label: Text('补评审'),
                        onPressed: _busyStage == null
                            ? () => _fill(a, alsoReview: true)
                            : null,
                      ),
                    ),
                  )
                else
                  ReviewCard(review: review, transcript: a.transcript),
                if (_busyStage != null && i == 0)
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(_busyStage!,
                        style: const TextStyle(fontSize: 12)),
                  ),
                const SizedBox(height: 8),
              ]);
            },
          );
        },
      ),
    );
  }
}
