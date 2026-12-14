import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../data/topics.dart' show kRehearsalCategory;
import 'review_result.dart';
import 'weakness_profile.dart' show WeaknessEntry, parseWeaknessEntries;

export 'review_result.dart'
    show
        ReviewResult,
        ReviewHighlight,
        ReviewFocus,
        ReviewMeta,
        ModelAnswer,
        parseReview,
        dimsFor,
        kDimDescriptions,
        kCapabilityDims,
        kObjectiveDims,
        kRadarDims,
        isValidWeaknessId,
        speechRateOf,
        splitByHighlights;

// buildReviewPrompt 公开参数类型随包导出（消费方不依赖 weakness_profile 私引）
export 'weakness_profile.dart' show WeaknessEntry;

/// 硅基流动服务层：转写（SenseVoice，免费档）+ 评审（DeepSeek Flash）。
/// key 从 SharedPreferences 读，禁止硬编码/打包进 APK。
/// 评审结果/解析在 review_result.dart（纯 Dart，供统计层复用）。

const kSiliconFlowTranscribeModel = 'FunAudioLLM/SenseVoiceSmall';
const kSiliconFlowReviewModel = 'deepseek-ai/DeepSeek-V4.1-Flash';

/// 评审 prompt 版本（GPT 5.2 评审规范）：随评审入库 meta，模型/prompt 升级不丢历史语境。
/// v1：四维+建议+highlights；v2：+focus 单点聚焦与上次目标对照（Phase 1a）；
/// v3：+modelAnswer 示范回答与思路卡（2026-12-09 A+B 轮）；
/// v4：+weaknessHits 短板当场逐条标记（工票 #29，ADR-0003 效果线）。
const kPromptVersion = 'v4';
const kTranscribeEndpoint =
    'https://api.siliconflow.cn/v1/audio/transcriptions';
const kChatEndpoint = 'https://api.siliconflow.cn/v1/chat/completions';
const kKeyPref = 'siliconflow_api_key';

/// 读用户配置的 API key（未配置返回 null）。
Future<String?> siliconflowKey() async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getString(kKeyPref);
}

/// 测试 key 有效性：发最小对话请求（max_tokens 5）。
/// 返回 null = 有效；否则返回人话错误（复用状态码映射）。
/// [client] 可注入（测试用 MockClient，生产缺省走真实网络）。
Future<String?> testApiKey(String key, {http.Client? client}) async {
  final http.Client effective = client ?? http.Client();
  try {
    final resp = await effective
        .post(
          Uri.parse(kChatEndpoint),
          headers: {
            'Authorization': 'Bearer $key',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'model': kSiliconFlowReviewModel,
            'messages': [
              {'role': 'user', 'content': '回复OK'},
            ],
            'max_tokens': 5,
          }),
        )
        .timeout(const Duration(seconds: 10));
    if (resp.statusCode == 200) return null;
    return _mapHttpError(resp.statusCode);
  } catch (_) {
    return '网络不通，请检查网络后重试';
  }
}

/// 组装评审 prompt（公开入口，按类别分发，候选6）：面试类用面试官四维，
/// 其余用表达教练四维，真实排练走听众三问两轴。
/// 必须注明「转写稿」——同音字误差（如「账目/帐目」）不应被当成用户口误。
String buildReviewPrompt({
  required String title,
  required String category,
  required String transcript,
  ReviewResult? previous,
  List<WeaknessEntry> weaknesses = const [],
  int? speechRate,
  String? goal,
}) {
  if (category == kRehearsalCategory) {
    return _rehearsalPrompt(
      title: title,
      transcript: transcript,
      previous: previous,
      speechRate: speechRate,
    );
  }
  return _coachPrompt(
    title: title,
    category: category,
    transcript: transcript,
    previous: previous,
    weaknesses: weaknesses,
    speechRate: speechRate,
    goal: goal,
  );
}

/// 教练/面试官评审（六轴）：训练语义块（画像短板/练前目标）只在此路注入。
/// [previous]：同话题上一次评审（A2 历史对比）——带上次分数+建议让 AI 跟踪进步。
/// [weaknesses]：短板清单 v2（含 id，工票 #29）——同一份清单两用（合并一个
/// block）：①逐条标记——要求输出 weaknessHits（本次转写稿中又出现的短板 id，
/// GLOSSARY「短板」：当场判定，不做事后比对）；②参考用法——重点检查改善
/// + focus 优先从短板里选（#21 定案，短板里没有的新毛病照选）。
/// [speechRate]：本地算的语速（字/分），给流畅类维度客观锚；null 不注入。
String _coachPrompt({
  required String title,
  required String category,
  required String transcript,
  ReviewResult? previous,
  List<WeaknessEntry> weaknesses = const [],
  int? speechRate,
  String? goal,
}) {
  final role = category == '面试模拟' ? '你是一位资深面试官' : '你是一位专业的表达教练';
  final dims = dimsFor(category)
      .map((d) => '$d（${kDimDescriptions[d]}）')
      .join('、');
  final prevBlock = previous == null
      ? ''
      : '''

【上次评审】分数：${previous.scores.entries.map((e) => '${e.key} ${e.value}').join('、')}。
上次的改进建议（本次请重点检查这些点有没有练到）：
${previous.suggestions.map((s) => '- $s').join('\n')}
${previous.focus != null ? '\n上次给定的训练目标：${previous.focus!.nextGoal}（针对问题：${previous.focus!.problem}）——本次重点检查是否做到，并在改进建议中明确回应执行情况。\n' : ''}''';
  // T2（工票 #29）：短板注入从「参考性提示」升级为「逐条标记」——同一份
  // 清单两种用法合并一个 block；清单为空时整段与输出要求都不出现
  final weaknessBlock = weaknesses.isEmpty
      ? ''
      : '''

【用户短板清单】（跨题反复出现的共性毛病，本次两用）：
${weaknesses.map((w) => '- ${w.id}（${w.dim}）：${w.text}').join('\n')}
- 逐条标记：本次转写稿里又出现的短板，把它的 id 放进输出 JSON 的 weaknessHits 数组（没出现的不放；一条都没出现输出空数组）。
- 本次评审请重点检查这些短板有没有改善；选 focus 时优先从本次出现的短板里选一个有原文证据的，短板里没有的新毛病照选。
''';
  final rateBlock = speechRate == null
      ? ''
      : '''

【客观语音指标】语速 $speechRate 字/分（正常中文口语 180-240 字/分，偏快易含糊，偏慢易拖沓）——「表达流畅」相关维度请参考此值。
''';
  // 练前目标（GLOSSARY Q4-B）：目标-反馈对齐，否则目标不建
  final goalBlock = goal == null || goal.isEmpty
      ? ''
      : '''

【练前目标】学员录音前自设：采用「$goal」结构组织本次陈述。请检查目标执行情况：结构是否清晰可辨、是否贯穿全篇，并在「结构清晰」维度点评与改进建议中给出对齐反馈。
''';
  // 清单非空时输出 schema 收第七键；为空时键数与要求均不出现（工票 #29）
  final hitsKey = weaknesses.isEmpty
      ? ''
      : '、weaknessHits（字符串数组：本次转写稿里又出现的短板 id，从上面清单的 id 里选；一条都没出现输出 []）';
  final keyCount = weaknesses.isEmpty ? '六个键' : '七个键';
  return '''
$role。以下是一次即兴阐述的语音转写稿（注意：是语音转写文本，同音字/标点误差由转写产生，不是用户的口误，不应作为扣分点）。
$prevBlock$weaknessBlock$rateBlock$goalBlock【题目】$title（类别：$category）
【转写稿】$transcript

请按以下要求评审：
1. 四个维度各打 1-10 分：$dims
2. 严格输出 JSON，$keyCount：scores（维度名→整数分值）、comments（维度名→一句话点评，指出具体表现）、suggestions（最多 3 条具体改进建议，字符串数组，每条须引用或针对转写稿的具体内容）、highlights（从转写稿摘 1~2 句原句的数组：{"quote":"逐字摘自转写稿的原句","type":"good 或 fix","note":"好在哪里/问题是什么","rewrite":仅 fix 时给教练版改写}）、focus（{"problem":"本次最突出的一个问题","evidence":"逐字引用转写稿中的原文证据","nextGoal":"下一次表达的一个具体可执行目标"}——problem 从建议中只选一件最值得改的事，nextGoal 具体到下次能做到）、modelAnswer（{"text":"针对同一道题写一段 150-200 字的 60 秒示范回答：用你建议的结构、并刻意示范学员本次缺失的要素（对齐 focus.problem），口播语感不要书面腔","why":"一句话说明这段示范好在哪，对齐 focus"}）$hitsKey
3. 全部中文，总输出不超过 500 字，除 JSON 外不要输出任何其他文字。
4. 顺手清点口头禅：统计转写稿里的填充词（然后、就是、那个、这个、呃、嗯、其实、对吧、也就是说等），若某词出现 3 次以上，在 suggestions 中具体指出（如「口头禅：『然后』出现了 5 次，试着停顿代替」）；没有则不提。${previous != null ? '5. 点评中适当指出与上次评审相比的进退（如「比上次进步：举了实例」）。' : ''}''';
}

/// 真实排练（GLOSSARY）：听众视角反馈，不走六轴教练评审。评分轴为
/// 「主张明确/行动清晰」，与六轴不同 → 不混入画像（providers 层已排除）；
/// weaknesses/goal 不适用（画像短板与结构模板是训练语义，真实任务不听这套），
/// 故接口不收这两个参。
String _rehearsalPrompt({
  required String title,
  required String transcript,
  ReviewResult? previous,
  int? speechRate,
}) {
  final prevBlock = previous == null
      ? ''
      : '''

【上次排练同一场合】分数：${previous.scores.entries.map((e) => '${e.key} ${e.value}').join('、')}。
上次的反馈（本次重点检查这些点说清了没有）：
${previous.suggestions.map((s) => '- $s').join('\n')}
''';
  final rateBlock = speechRate == null
      ? ''
      : '''

【客观语音指标】语速 $speechRate 字/分（正常中文口语 180-240 字/分）。
''';
  return '''
你是一位直接的听众（主管、客户或同事），刚听完学员为真实场合准备的一段陈述。以下是语音转写稿（注意：同音字/标点误差由转写产生，不是用户的口误）。
$prevBlock$rateBlock【场合】$title
【转写稿】$transcript

听完后请回答听众三问：
1. 他的核心主张是什么？
2. 他要我做什么决定或行动？
3. 支撑主张的关键依据是什么？

请按以下要求输出：
1. 两个维度各打 1-10 分：主张明确（听完能否一句话复述他的主张）、行动清晰（听众是否明确知道被要求做什么）
2. 严格输出 JSON，四个键：scores（维度名→整数分值）、comments（维度名→一句话点评，先直接回答对应的听众三问，再点评）、suggestions（最多 3 条：指出没说清的关键信息，如「要延到哪天没说」，每条须引用或针对转写稿的具体内容）、highlights（从转写稿摘 1~2 句原句的数组：{"quote":"逐字摘自转写稿的原句","type":"good 或 fix","note":"好在哪里/问题是什么","rewrite":仅 fix 时给教练版改写}）
3. 全部中文，总输出不超过 300 字，除 JSON 外不要输出任何其他文字。''';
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

/// 剥 ```json 围栏：LLM 常带 markdown fence（曾缺失导致 Undefined name）。
String _stripFence(String body) {
  var s = body.trim();
  if (s.startsWith('```')) {
    final firstNl = s.indexOf('\n');
    if (firstNl > 0) s = s.substring(firstNl + 1);
    if (s.endsWith('```')) {
      s = s.substring(0, s.length - 3);
    }
    s = s.trim();
  }
  return s;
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
    ReviewResult? previous,
    List<WeaknessEntry> weaknesses = const [],
    int? speechRate,
    String? goal,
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
                'content': buildReviewPrompt(
                  title: title,
                  category: category,
                  transcript: transcript,
                  previous: previous,
                  weaknesses: weaknesses,
                  speechRate: speechRate,
                  goal: goal,
                ),
              },
            ],
            'max_tokens': 1200,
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
    final content = (data['choices']?[0]?['message']?['content']) as String?;
    if (content == null) {
      throw const FormatException('评审响应缺 choices 内容');
    }
    final parsed = parseReview(content);
    // 元信息随评审入库（GPT 5.2 评审规范）：模型名 + prompt 版本，历史不丢语境
    return ReviewResult(
      scores: parsed.scores,
      comments: parsed.comments,
      suggestions: parsed.suggestions,
      highlights: parsed.highlights,
      focus: parsed.focus,
      meta: ReviewMeta(
        model: kSiliconFlowReviewModel,
        promptVersion: kPromptVersion,
      ),
      modelAnswer: parsed.modelAnswer,
      // v4（工票 #29）：当场短板标记随评审入库（追问轮不注入清单，不透传）
      weaknessHits: parsed.weaknessHits,
    );
  }
}

/// 思路卡单条起头角度（GLOSSARY「思路卡」）：脑袋空空时的脚手架——
/// 只给角度与方向，不写成段（防照念；用户用自己的话讲）。
class IdeaAngle {
  final String angle; // 切入角度（短语）
  final String thesis; // 一句核心主张
  final String example; // 一个例子方向（短语）

  const IdeaAngle({
    required this.angle,
    required this.thesis,
    required this.example,
  });

  Map<String, dynamic> toJson() => {
    'angle': angle,
    'thesis': thesis,
    'example': example,
  };

  factory IdeaAngle.fromJson(Map<String, dynamic> d) => IdeaAngle(
    angle: d['angle'] as String,
    thesis: d['thesis'] as String,
    example: d['example'] as String,
  );
}

/// 解析思路卡 JSON（与 SiliconFlowIdeas.generate 解耦可测）：
/// 兼容 {"ideas":[...]} 包装与裸数组；非数组抛 FormatException，缺字段条目丢弃。
List<IdeaAngle> parseIdeaAngles(String body) {
  final decoded = jsonDecode(_stripFence(body));
  final list = decoded is Map<String, dynamic> ? decoded['ideas'] : decoded;
  if (list is! List || list.isEmpty) {
    throw const FormatException('思路卡输出必须是数组');
  }
  return [
    for (final item in list)
      if (item is Map<String, dynamic> &&
          item['angle'] is String &&
          item['thesis'] is String &&
          item['example'] is String)
        IdeaAngle.fromJson(item),
  ];
}

/// 思路卡生成（GLOSSARY「思路卡」）：题目 → 3 个起头角度。
/// 按需触发（默认收起防照念），结果由调用方按题缓存。
class SiliconFlowIdeas {
  final String apiKey;
  SiliconFlowIdeas(this.apiKey);

  Future<List<IdeaAngle>> generate({
    required String title,
    required String category,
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
                    '你是即兴表达教练。学员拿到下面这道题脑袋空空、没有思路，你只负责帮他「起个头」，不代写全文。\n'
                    '【题目】$title（类别：$category）\n\n'
                    '给出 3 个互相不同的切入角度，每个角度包含：一句可主张的核心观点、一个例子方向（点明类型即可，如"用公司跨部门协作的经历"）。角度要普通人能谈，避开套话立场。\n\n'
                    '严格输出 JSON：{"ideas":[{"angle":"切入角度（10字内）","thesis":"一句核心主张（30字内）","example":"例子方向（20字内）"}]}（最多 3 项），全部中文，除 JSON 外不要输出任何其他文字。',
              },
            ],
            'max_tokens': 500,
            'temperature': 0.7,
            'response_format': {'type': 'json_object'},
          }),
        )
        .timeout(const Duration(seconds: 60));
    if (resp.statusCode != 200) {
      throw Exception(_mapHttpError(resp.statusCode));
    }
    final data = jsonDecode(resp.body);
    final content = (data['choices']?[0]?['message']?['content']) as String?;
    if (content == null) {
      throw const FormatException('思路卡响应缺内容');
    }
    return parseIdeaAngles(content);
  }
}

/// 短板聚类 prompt（公开纯函数，测试不花 API；形态对齐 buildReviewPrompt）。
/// v2（工票 #28）：[previous] 上一版清单进 prompt 作对照——id 稳定性的来源，
/// LLM 对照决定延续旧 id（同一条毛病）或发新 id；为空（首次）时无对照段。
/// 输出 schema：{"weaknesses":[{"id","dim","text"}]}，dim 限六角板块
/// （校验在 weakness_profile.dart，非法拒收）。
String buildWeaknessClusterPrompt({
  required List<String> suggestions,
  List<WeaknessEntry> previous = const [],
}) {
  final prevBlock = previous.isEmpty
      ? ''
      : '''

【上一版短板清单】（对照决定 id：仍被这批建议支持的老毛病延续旧 id、文字可微调；新毛病发新 id，板块内序号接着上一版编）：
${previous.map((w) => '- ${w.id}（${w.dim}）：${w.text}').join('\n')}
''';
  return '''
以下是同一位用户即兴表达练习中 AI 教练给出的历次改进建议（共 ${suggestions.length} 条）：
${suggestions.map((s) => '- $s').join('\n')}
$prevBlock
请归纳出 2~3 条他的**共性短板**（跨题目反复出现的模式，如「观点缺乏事例支撑」），优先延续上一版清单中仍被这批建议支持的短板；每条短板归入一个能力板块——只能从这六个里选：${kRadarDims.join('、')}。

严格输出 JSON：{"weaknesses":[{"id":"板块-序号（如「内容深度-1」；id 的板块必须与 dim 相同）","dim":"能力板块（六选一）","text":"短板描述（不超过 20 字）"}]}，全部中文，除 JSON 外不要输出任何其他文字。''';
}

/// 弱点画像生成 v2（GLOSSARY「短板」）：把历次改进建议聚成 2-3 条共性
/// 短板，每条 {id,dim,text}——id 由 LLM 对照 [previous] 上一版清单决定
/// （延续旧 id 表同一条毛病，新毛病发新 id）。
/// 建议为空/太少时返回空表（不编造）；输出校验在 weakness_profile.dart
/// （缺键/dim 非六角/id 非法 → FormatException，上层走既有回退）。
class SiliconFlowProfileGen {
  final String apiKey;
  SiliconFlowProfileGen(this.apiKey);

  Future<List<WeaknessEntry>> generate({
    required List<String> suggestions,
    List<WeaknessEntry> previous = const [],
  }) async {
    if (suggestions.length < 3) return const [];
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
                'content': buildWeaknessClusterPrompt(
                    suggestions: suggestions, previous: previous),
              },
            ],
            // v2 结构化输出（id/dim/text）比裸字符串长，留足空间防截断
            'max_tokens': 300,
            'temperature': 0.2,
            'response_format': {'type': 'json_object'},
          }),
        )
        .timeout(const Duration(seconds: 60));
    if (resp.statusCode != 200) {
      throw Exception(_mapHttpError(resp.statusCode));
    }
    final data = jsonDecode(resp.body);
    final content = (data['choices']?[0]?['message']?['content']) as String?;
    if (content == null) {
      throw const FormatException('画像响应缺 choices 内容');
    }
    return parseWeaknessEntries(content);
  }
}

/// 追问模拟（GLOSSARY「应变力」）：就转写稿提一个最刁钻的追问。
/// 返回追问文本；转写为空抛 FormatException。
class SiliconFlowFollowup {
  final String apiKey;
  SiliconFlowFollowup(this.apiKey);

  Future<String> generate({
    required String title,
    required String category,
    required String transcript,
  }) async {
    if (transcript.trim().isEmpty) {
      throw const FormatException('转写为空，无从追问');
    }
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
                    '''你是${category == '面试模拟' ? '一位资深面试官' : '一位毒舌的听众'}。刚听完一段关于「$title」的即兴陈述，转写稿如下：
$transcript

请提出**一个**最刁钻的追问：挑他论述里最薄弱、最含糊或最想回避的点，要求具体到内容（不要泛泛的「还有呢」）。30 字以内，只输出问题本身，不要任何其他文字。''',
              },
            ],
            'max_tokens': 100,
            'temperature': 0.7,
          }),
        )
        .timeout(const Duration(seconds: 60));
    if (resp.statusCode != 200) {
      throw Exception(_mapHttpError(resp.statusCode));
    }
    final data = jsonDecode(resp.body);
    final content = (data['choices']?[0]?['message']?['content']) as String?;
    if (content == null || content.trim().isEmpty) {
      throw const FormatException('追问响应缺内容');
    }
    return _stripFence(content).trim();
  }

  /// 追问回答评审：只打应变力单角（1-10）+ 一句话点评 + 一条建议。
  Future<ReviewResult> review({
    required String category,
    required String originalTranscript,
    required String question,
    required String answer,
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
                    '''你是${category == '面试模拟' ? '一位资深面试官' : '一位表达教练'}。用户先做了即兴陈述，被追问后临场作答。考察点：**应变力**（被追问时是否接得住、不慌不躲、调整得快）。
【原陈述】$originalTranscript
【追问】$question
【追问回答（语音转写，同音字误差不是口误）】$answer

严格输出 JSON：{"scores":{"应变力":整数1-10},"comments":{"应变力":"一句话点评"},"suggestions":["最多两条建议"]}。总输出 100 字以内，除 JSON 外不要输出任何其他文字。''',
              },
            ],
            'max_tokens': 300,
            'temperature': 0.3,
            'response_format': {'type': 'json_object'},
          }),
        )
        .timeout(const Duration(seconds: 60));
    if (resp.statusCode != 200) {
      throw Exception(_mapHttpError(resp.statusCode));
    }
    final data = jsonDecode(resp.body);
    final content = (data['choices']?[0]?['message']?['content']) as String?;
    if (content == null) {
      throw const FormatException('追问评审响应缺内容');
    }
    final parsed = parseReview(content);
    // 与主链一致：元信息随评审入库；追问轮无短板清单可对照，weaknessHits 不透传
    return ReviewResult(
      scores: parsed.scores,
      comments: parsed.comments,
      suggestions: parsed.suggestions,
      highlights: parsed.highlights,
      focus: parsed.focus,
      meta: ReviewMeta(
        model: kSiliconFlowReviewModel,
        promptVersion: kPromptVersion,
      ),
      modelAnswer: parsed.modelAnswer,
    );
  }
}

/// 生成话题：DeepSeek 按类别出新题，schema 与打包题库一致。
/// 返回原始 JSON 数组（id 由调用方按 gen-<类别>-<时间戳> 规则补）。
class SiliconFlowTopicGen {
  final String apiKey;
  SiliconFlowTopicGen(this.apiKey);

  Future<List<Map<String, dynamic>>> generate({
    required String category,
    required int count,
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
                    '''
为中文即兴表达训练出 $count 道「$category」类话题。要求：
1. 贴近真实表达场景，题目一句话，避免与常见面试题雷同
2. 每题给 timeLimitSec（120 或 180）和 2~3 个词的 hint（切入角度提示）
3. 每题必须先想清楚本题练什么能力，再打标签：primaryDim 从「结构清晰、内容深度、应变力、感染力」四选一（观点类选内容深度，怎么办/流程类选结构清晰，压力/追问类选应变力，需要打动听众的选感染力）；subDims 从同一列表选 0~2 个次练板块，逗号分隔
4. 严格输出 JSON：{"topics":[{"title":"...","timeLimitSec":180,"hint":"...","primaryDim":"...","subDims":"..."}]}，不要输出任何其他文字''',
              },
            ],
            'max_tokens': 1500,
            'temperature': 0.8,
            'response_format': {'type': 'json_object'},
          }),
        )
        .timeout(const Duration(seconds: 90));
    if (resp.statusCode != 200) {
      throw Exception(_mapHttpError(resp.statusCode));
    }
    final data = jsonDecode(resp.body);
    final content = (data['choices']?[0]?['message']?['content']) as String?;
    if (content == null) {
      throw const FormatException('生成响应缺 choices 内容');
    }
    final parsed = jsonDecode(_stripFence(content));
    final list = parsed is Map<String, dynamic> ? parsed['topics'] : parsed;
    if (list is! List || list.isEmpty) {
      throw const FormatException('生成结果缺 topics 列表');
    }
    return [
      for (final t in list)
        if (t is Map<String, dynamic> &&
            t['title'] is String &&
            (t['timeLimitSec'] is int || t['timeLimitSec'] is num))
          {
            'title': t['title'] as String,
            'timeLimitSec': (t['timeLimitSec'] as num).toInt(),
            if (t['hint'] is String) 'hint': t['hint'] as String,
            if (t['primaryDim'] is String)
              'primaryDim': t['primaryDim'] as String,
            if (t['subDims'] is String) 'subDims': t['subDims'] as String,
          },
    ];
  }
}
