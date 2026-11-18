import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// 硅基流动服务层：转写（SenseVoice，免费档）+ 评审（DeepSeek Flash）。
/// key 从 SharedPreferences 读，禁止硬编码/打包进 APK。

const kSiliconFlowTranscribeModel = 'FunAudioLLM/SenseVoiceSmall';
const kSiliconFlowReviewModel = 'deepseek-ai/DeepSeek-V4.1-Flash';
const kTranscribeEndpoint = 'https://api.siliconflow.cn/v1/audio/transcriptions';
const kChatEndpoint = 'https://api.siliconflow.cn/v1/chat/completions';
const kKeyPref = 'siliconflow_api_key';

/// 评审结果：四维分数 + 点评 + 建议。
class ReviewResult {
  final Map<String, int> scores;
  final Map<String, String> comments;
  final List<String> suggestions;

  const ReviewResult({
    required this.scores,
    required this.comments,
    required this.suggestions,
  });
}

/// 读用户配置的 API key（未配置返回 null）。
Future<String?> siliconflowKey() async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getString(kKeyPref);
}

/// 剥 ```json 围栏：LLM 常带 markdown fence，直接 jsonDecode 会炸。
String _stripFence(String body) {
  var s = body.trim();
  if (s.startsWith('```')) {
    // 去首行 fence 标记
    final firstNl = s.indexOf('\n');
    if (firstNl > 0) s = s.substring(firstNl + 1);
    if (s.endsWith('```')) {
      s = s.substring(0, s.length - 3);
    }
    s = s.trim();
  }
  return s;
}

/// 解析评审 JSON：缺三键之一抛 FormatException（宁可不展示也不展示残缺报告）。
ReviewResult parseReview(String body) {
  final data = jsonDecode(_stripFence(body));
  if (data is! Map<String, dynamic>) {
    throw const FormatException('评审输出顶层必须是 JSON 对象');
  }
  final scores = data['scores'];
  final comments = data['comments'];
  final suggestions = data['suggestions'];
  if (scores is! Map<String, dynamic> ||
      comments is! Map<String, dynamic> ||
      suggestions is! List) {
    throw const FormatException('评审输出缺 scores/comments/suggestions');
  }
  // 分值必须是 int：字符串 "8"/小数 7.5 一律拒收（宁缺不残），上层走重试
  for (final v in scores.values) {
    if (v is! int) {
      throw const FormatException('分值必须是整数');
    }
  }
  for (final v in comments.values) {
    if (v is! String) {
      throw const FormatException('点评必须是字符串');
    }
  }
  return ReviewResult(
    scores: {for (final e in scores.entries) e.key: e.value as int},
    comments: {for (final e in comments.entries) e.key: e.value as String},
    suggestions: [for (final s in suggestions) if (s is String) s],
  );
}

/// 组装评审 prompt：面试类用面试官四维，其余用表达教练四维。
/// 必须注明「转写稿」——同音字误差（如「账目/帐目」）不应被当成用户口误。
String buildReviewPrompt({
  required String title,
  required String category,
  required String transcript,
}) {
  final isInterview = category == '面试模拟';
  final dims = isInterview
      ? '切题度（是否回答了题目要求）、结构化表达（是否用 STAR：情境-任务-行动-结果）、逻辑严谨（论证是否有漏洞）、自信流畅（语气是否笃定不犹疑）'
      : '内容深度（观点是否有洞察而非套话）、结构清晰（起承转合是否完整）、语言表达（是否精准简洁）、说服力（论据是否支撑论点）';
  final role = isInterview
      ? '你是一位资深面试官'
      : '你是一位专业的表达教练';
  return '''
$role。以下是一次即兴阐述的语音转写稿（注意：是语音转写文本，同音字/标点误差由转写产生，不是用户的口误，不应作为扣分点）。

【题目】$title（类别：$category）
【转写稿】$transcript

请按以下要求评审：
1. 四个维度各打 1-10 分：$dims
2. 严格输出 JSON，三个键：scores（维度名→整数分值）、comments（维度名→一句话点评，指出具体表现）、suggestions（最多 3 条具体改进建议，字符串数组，每条须引用或针对转写稿的具体内容）
3. 全部中文，总输出不超过 250 字，除 JSON 外不要输出任何其他文字。
''';
}

/// 状态码映射成人话（用户可按提示自救）。
String _mapHttpError(int status) {
  switch (status) {
    case 401:
      return 'API key 无效，请在设置页检查';
    case 429:
      return '限流了，请稍后再试';
    default:
      return '服务返回 $status';
  }
}

/// 转写：m4a 直传 SenseVoice，返回文本。
class SiliconFlowTranscript {
  final String apiKey;
  SiliconFlowTranscript(this.apiKey);

  Future<String> transcribe(String path) async {
    final req = http.MultipartRequest('POST', Uri.parse(kTranscribeEndpoint))
      ..headers['Authorization'] = 'Bearer $apiKey'
      ..fields['model'] = kSiliconFlowTranscribeModel
      ..files.add(await http.MultipartFile.fromPath('file', path));
    final resp = await req.send().timeout(const Duration(seconds: 60));
    if (resp.statusCode != 200) {
      throw Exception(_mapHttpError(resp.statusCode));
    }
    final body = await resp.stream.bytesToString();
    final data = jsonDecode(body);
    if (data is Map<String, dynamic> && data['text'] is String) {
      return data['text'] as String;
    }
    throw const FormatException('转写响应缺 text 字段');
  }
}

/// 评审：转写稿 → DeepSeek 结构化 JSON。
class SiliconFlowReview {
  final String apiKey;
  SiliconFlowReview(this.apiKey);

  Future<ReviewResult> review({
    required String title,
    required String category,
    required String transcript,
  }) async {
    final resp = await http
        .post(
          Uri.parse(kChatEndpoint),
          headers: {
            'Authorization': 'Bearer $apiKey',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'model': kSiliconFlowReviewModel,
            'messages': [
              {
                'role': 'user',
                'content':
                    buildReviewPrompt(title: title, category: category, transcript: transcript),
              },
            ],
            'max_tokens': 600,
            'temperature': 0.3,
            // 源头约束 JSON 合法性：偶发围栏/多余文字的格式异常大幅减少
            'response_format': {'type': 'json_object'},
          }),
        )
        .timeout(const Duration(seconds: 60));
    if (resp.statusCode != 200) {
      throw Exception(_mapHttpError(resp.statusCode));
    }
    final data = jsonDecode(resp.body);
    final content =
        (data['choices']?[0]?['message']?['content']) as String?;
    if (content == null) {
      throw const FormatException('评审响应缺 choices 内容');
    }
    return parseReview(content);
  }
}
