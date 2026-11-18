import 'dart:convert';

import '../data/db.dart';
import 'siliconflow.dart';

/// 即兴尝试管线：转写 → 评审 → 回填 的深模块。
/// Interface：run（跑剩余阶段，跳过已回填的）。编码对称收编：
/// encodeReview 与 parseReview 同居 service 层（此前 2 页各手搓 encode）。
enum AttemptStage { transcribing, reviewing, }

/// 缺 key 与阶段失败分开表达，调用方按需引导/重试。
class AttemptOutcome {
  final bool ok;
  final bool missingKey;
  final AttemptStage? failedAt; // 失败发生在哪个阶段
  final ReviewResult? review; // 成功时携带
  const AttemptOutcome({
    required this.ok,
    this.missingKey = false,
    this.failedAt,
    this.review,
  });
}

/// ReviewResult → 存库 JSON（与 parseReview 互逆，唯一实现）。
String encodeReview(ReviewResult r) => jsonEncode({
      'scores': r.scores,
      'comments': r.comments,
      'suggestions': r.suggestions,
    });

class AttemptPipeline {
  final AppDb db;
  final String Function() apiKey;
  /// 音频文件名 → 绝对路径（path_provider 依赖由构造注入，测试可替假）。
  final Future<String> Function(String filePath) resolveAudioPath;

  AttemptPipeline({
    required this.db,
    required this.apiKey,
    required this.resolveAudioPath,
  });

  AttemptStage? _stage;
  AttemptStage? get currentStage => _stage;

  /// 跑管线：transcript/review 已回填的阶段直接跳过（重试只补缺的）。
  Future<AttemptOutcome> run(SpeechAttempt attempt,
      {required String title, required String category}) async {
    final key = apiKey();
    if (key.isEmpty) {
      return const AttemptOutcome(ok: false, missingKey: true);
    }
    try {
      var transcript = attempt.transcript;
      if (transcript == null) {
        _stage = AttemptStage.transcribing;
        final path = await resolveAudioPath(attempt.filePath);
        transcript = await SiliconFlowTranscript(key).transcribe(path);
        await db.updateAttemptTranscript(attempt.id, transcript);
      }
      _stage = AttemptStage.reviewing;
      final review = await SiliconFlowReview(key)
          .review(title: title, category: category, transcript: transcript);
      await db.updateAttemptReview(attempt.id, encodeReview(review));
      _stage = null;
      return AttemptOutcome(ok: true, review: review);
    } catch (_) {
      return AttemptOutcome(ok: false, failedAt: _stage);
    }
  }
}
