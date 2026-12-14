import 'dart:convert';

import '../data/db.dart';
import 'siliconflow.dart';

/// 即兴尝试管线：转写 → 评审 → 回填 的深模块。
/// Interface：run（跑剩余阶段，跳过已回填的）。编码对称收编：
/// encodeReview 与 parseReview 同居 service 层（此前 2 页各手搓 encode）。
enum AttemptStage { transcribing, reviewing }

/// 缺 key 与阶段失败分开表达，调用方按需引导/重试。
class AttemptOutcome {
  final bool ok;
  final bool missingKey;
  final AttemptStage? failedAt; // 失败发生在哪个阶段
  final ReviewResult? review; // 成功时携带
  final ReviewResult? previous; // 本次评审所对比的上次（A2 展示用）
  final String? transcript; // 本次入库的转写稿（追问轮返回；常规路调用方自取）
  final int? attemptId; // 追问轮新建行的 id（调用方补写 metrics 用）
  const AttemptOutcome({
    required this.ok,
    this.missingKey = false,
    this.failedAt,
    this.review,
    this.previous,
    this.transcript,
    this.attemptId,
  });
}

/// ReviewResult → 存库 JSON（与 parseReview 互逆，唯一实现）。
String encodeReview(ReviewResult r) => jsonEncode({
  'scores': r.scores,
  'comments': r.comments,
  'suggestions': r.suggestions,
  if (r.highlights.isNotEmpty)
    'highlights': [
      for (final h in r.highlights)
        {
          'quote': h.quote,
          'type': h.type,
          if (h.note != null) 'note': h.note,
          if (h.rewrite != null) 'rewrite': h.rewrite,
        },
    ],
  if (r.focus != null)
    'focus': {
      'problem': r.focus!.problem,
      'evidence': r.focus!.evidence,
      'nextGoal': r.focus!.nextGoal,
    },
  if (r.meta != null)
    'meta': {'model': r.meta!.model, 'promptVersion': r.meta!.promptVersion},
  if (r.modelAnswer != null)
    'modelAnswer': {'text': r.modelAnswer!.text, 'why': r.modelAnswer!.why},
  if (r.weaknessHits != null) 'weaknessHits': r.weaknessHits,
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
  /// A2：评 review 前查同话题上一次已评审 attempt，带上次分数+建议进 prompt。
  /// [weaknesses]：短板清单 v2（含 id，工票 #29）——进评审 prompt 当场逐条
  /// 标记（weaknessHits）+ 参考用法；调用方读 weaknessProfileV2Provider。
  /// [onStage]：阶段推进回调（转写→评审），无 UI 的调用方可不传。
  Future<AttemptOutcome> run(
    SpeechAttempt attempt, {
    required String title,
    required String category,
    List<WeaknessEntry> weaknesses = const [],
    String? goal,
    void Function(AttemptStage stage)? onStage,
  }) async {
    final key = apiKey();
    if (key.isEmpty) {
      return const AttemptOutcome(ok: false, missingKey: true);
    }
    try {
      var transcript = attempt.transcript;
      if (transcript == null) {
        _stage = AttemptStage.transcribing;
        onStage?.call(_stage!);
        final path = await resolveAudioPath(attempt.filePath);
        transcript = await SiliconFlowTranscript(key).transcribe(path);
        // 静音/没录到人声：转写为空。瞎评一份无意义报告会误导学员，
        // 且追问链已有同款拦截（SiliconFlowFollowup.generate）——主链对齐
        if (transcript.trim().isEmpty) {
          return AttemptOutcome(ok: false, failedAt: AttemptStage.transcribing);
        }
        await db.updateAttemptTranscript(attempt.id, transcript);
      }
      _stage = AttemptStage.reviewing;
      onStage?.call(_stage!);
      // A2：上一次评审（同话题、更早的 attempt、review 可解析）
      final previous = await _previousReview(attempt);
      // A 语速指标：本地算，注入 prompt 让流畅维度有客观锚
      final rate = speechRateOf(transcript, attempt.durationSec);
      final review = await SiliconFlowReview(key).review(
        title: title,
        category: category,
        transcript: transcript,
        previous: previous,
        weaknesses: weaknesses,
        speechRate: rate,
        goal: goal,
      );
      await db.updateAttemptReview(attempt.id, encodeReview(review));
      _stage = null;
      return AttemptOutcome(ok: true, review: review, previous: previous);
    } catch (_) {
      return AttemptOutcome(ok: false, failedAt: _stage);
    }
  }

  /// 同话题上一次成功评审（比 attempt.id 更早、review 非空且可解析）。
  Future<ReviewResult?> _previousReview(SpeechAttempt attempt) async {
    final rows = await db.attemptsOf(attempt.topicId);
    for (final r in rows) {
      if (r.id >= attempt.id) continue;
      if (r.review == null) continue;
      try {
        return parseReview(r.review!);
      } catch (_) {
        continue; // 坏 JSON 跳过——自愈路径已保证可补跑
      }
    }
    return null;
  }

  /// 追问轮管线（GLOSSARY「追问」，候选3自页面收编）：转写追问回答 →
  /// 单角评审 → 入库。与 run 共用 key 检查/转写/回填骨架；
  /// metrics 仍由调用方即测即存（attemptId 随 outcome 返回）。
  Future<AttemptOutcome> runFollowup({
    required String topicId,
    required String filePath, // 已是文件名（resolveAudioPath 拼回）
    required String category,
    required String question,
    required String originalTranscript,
    required int durationSec,
    void Function(AttemptStage stage)? onStage,
  }) async {
    final key = apiKey();
    if (key.isEmpty) {
      return const AttemptOutcome(ok: false, missingKey: true);
    }
    try {
      _stage = AttemptStage.transcribing;
      onStage?.call(_stage!);
      final answer = await SiliconFlowTranscript(key)
          .transcribe(await resolveAudioPath(filePath));
      _stage = AttemptStage.reviewing;
      onStage?.call(_stage!);
      final r = await SiliconFlowFollowup(key).review(
        category: category,
        originalTranscript: originalTranscript,
        question: question,
        answer: answer,
      );
      final id = await db.addAttempt(topicId, filePath, durationSec);
      await db.updateAttemptTranscript(id, answer);
      await db.updateAttemptReview(id, encodeReview(r));
      _stage = null;
      return AttemptOutcome(
        ok: true,
        review: r,
        transcript: answer,
        attemptId: id,
      );
    } catch (_) {
      return AttemptOutcome(ok: false, failedAt: _stage);
    }
  }
}
