import '../data/db.dart' show SpeechAttempt;
import '../data/materials.dart';
import '../data/topics.dart';
import 'ability_profile.dart';
import 'review_result.dart';
import 'weakness_profile.dart' show WeaknessEntry;

/// 处方（GLOSSARY Q5/Q8/Q9/Q10）：按能力画像选「今天练什么」，本地规则零 API。
/// 纯函数，注入 profile/topics/materials 即可测。
///
/// 选角规则（Q8）：
/// - 画像空（无任何打分样本）→ coldStart：给一道带标签题引导先练一次（Q10）。
/// - 有样本：打分四角中均分最低者优先；并列取六角固定序（防同分抖动）。
/// - 客观两角（吐字/流畅）暂不参与排序：无测量就没有分数（Q7），
///   v0.12/v0.13 测量落地后接入（GLOSSARY Q16 跟读分支届时接上）。
/// - 题池只收带 primaryDim 标签的题（Q13：无标签不进处方）；
///   选中角无题顺延下一候选角；全库无标签题 → coldStart 引导。
class Prescription {
  final String dim; // 主练板块
  final Topic? topic; // 即兴题；null 仅当全库无标签题
  final String focus; // 练前重点兜底文案（板块通用）
  final bool coldStart; // 画像空/无题：引导先完成一次即兴

  /// 该板块短板文字（#30 / ADR-0003）：选中板块在 v2 结构化清单里的
  /// 第一条短板；null = 该板块无短板，练前重点回退 [focus] 兜底文案。
  /// UI 渲染优先用它：「这次练你的短板 X」是跨题连续性的用户可见兑现。
  final String? weaknessText;

  /// 表达流畅角 → 4/3/2 重复讲（GLOSSARY Q16/Q19：唯一有 RCT 证据的流畅训练法）。
  final bool drill432;

  /// 吐字清晰角 → 跟读素材（Q11/Q16：跟读练吐字口气语速），非空时 topic 为 null。
  final String? readMaterialId;

  /// 间隔重练：本题已到遗忘曲线到期点（UI 显示「到期重练」徽标）。
  final bool due;

  const Prescription({
    required this.dim,
    this.topic,
    required this.focus,
    this.weaknessText,
    this.coldStart = false,
    this.drill432 = false,
    this.readMaterialId,
    this.due = false,
  });

  /// 练前重点显示文案（#27/#30）：有短板用短板，无短板回退 [focus] 兜底文案。
  /// 页面唯一出口，避免各处重复 `weaknessText ?? focus`。
  String get displayFocus => weaknessText ?? focus;
}

/// 各板块练前重点兜底文案（#30 后退为无短板时的回退；有短板时练前重点
/// = 该板块短板文字，见 prescribe 的 weaknesses 入参与 ADR-0003）。
const kDimFocus = {
  '结构清晰': '开口前先定框架：观点一句、理由两点、例子一个',
  '内容深度': '至少讲一个具体事例：有时间、有人物、有细节',
  '应变力': '中途故意换一次角度重讲，停顿别超过三秒',
  '感染力': '放慢语速，重点句之前停半拍再出口',
  '吐字清晰': '读清每个字，宁慢勿糊',
  '表达流畅': '句子读完再换气，别在词中间断',
};

int _daySeed(DateTime t) => t.year * 10000 + t.month * 100 + t.day;

Topic? _pick(List<Topic> pool, int seed, int skip) =>
    pool.isEmpty ? null : pool[(seed + skip) % pool.length];

/// 选中板块在 v2 短板清单里的第一条文字（#27/#30）：多条取清单序第一条
/// （清单序稳定 → 同输入同结果，防抖动）；板块无短板 / 清单空 → null。
/// 处方与自选题/实测会话页共用这条唯一规则（#27）。
String? weaknessTextFor(List<WeaknessEntry>? weaknesses, String? dim) {
  if (weaknesses == null || dim == null) return null;
  for (final w in weaknesses) {
    if (w.dim == dim) return w.text;
  }
  return null;
}

/// 练前重点显示规则唯一出口（#27/#30）：显式传入的短板文字优先（处方路由
/// 带入），否则按板块从 v2 清单取第一条，仍无才回退板块通用文案
/// [kDimFocus]；无板块（无标签题）且无短板 → null（页面不渲染该行）。
String? weaknessFocusText({
  String? weaknessText,
  List<WeaknessEntry>? weaknesses,
  String? dim,
}) =>
    weaknessText ??
    weaknessTextFor(weaknesses, dim) ??
    (dim == null ? null : kDimFocus[dim]);

/// 间隔重练（GLOSSARY Q3，2026-12-01 定案；v0.14 落地）：
/// 练过的题按遗忘曲线到期重现——第 1 次练后 1 天到期，再练后 3 天，之后 7 天循环。
/// [attempts] 该题的全部尝试（新→旧或乱序均可，内部取最晚一次）。
Set<String> dueTopicIds(List<SpeechAttempt> attempts, DateTime now) {
  final byTopic = <String, List<SpeechAttempt>>{};
  for (final a in attempts) {
    byTopic.putIfAbsent(a.topicId, () => []).add(a);
  }
  const intervals = [1, 3, 7];
  final due = <String>{};
  byTopic.forEach((id, list) {
    final last =
        list.reduce((a, b) => a.createdAt.isAfter(b.createdAt) ? a : b);
    final n = list.length.clamp(1, intervals.length);
    final dueAt = last.createdAt.add(Duration(days: intervals[n - 1]));
    if (!now.isBefore(dueAt)) due.add(id);
  });
  return due;
}

Prescription prescribe({
  required AbilityProfile profile,
  required List<Topic> topics,
  List<Material2> materials = const [],
  Set<String> dueIds = const {}, // 间隔重练：到期题优先（v0.14）
  Set<String> assessmentTopicIds = const {}, // 实测题（面试）不进处方（Q17）
  Set<String> excludeIds = const {}, // 短板闭环：排除刚练的题（done 态「接下来」卡）
  String? forceDim, // 短板闭环：用户指定板块，跳过最低板块优先规则（GLOSSARY 处方）
  List<WeaknessEntry>? weaknesses, // v2 短板清单：选中板块第一条带进练前重点（#30）
  int skip = 0,
  DateTime? now,
}) {
  final today = now ?? DateTime.now();
  final seed = _daySeed(today);
  final taggedPool = [
    for (final t in topics)
      if (t.primaryDim != null &&
          kDimFocus.containsKey(t.primaryDim) &&
          !assessmentTopicIds.contains(t.id) &&
          !excludeIds.contains(t.id))
        t
  ];

  // 候选角：有样本按均分升序在前（含已测量的客观两角），
  // 无样本按固定序殿后（不估分）
  final candidates = [
    ...[for (final d in kCapabilityDims) profile.dims[d]!],
    profile.dims['表达流畅']!,
    profile.dims['吐字清晰']!,
  ];
  candidates.sort((a, b) {
    final aa = a.avg, bb = b.avg;
    if (aa != null && bb != null) {
      final c = aa.compareTo(bb);
      if (c != 0) return c;
    }
    if ((aa == null) != (bb == null)) return aa == null ? 1 : -1;
    const order = [...kCapabilityDims, '表达流畅', '吐字清晰'];
    return order.indexOf(a.dim).compareTo(order.indexOf(b.dim));
  });

  // 指定板块（短板闭环）：排最前；无测量也能指定（吐字→跟读、流畅→重复讲本就不依赖均分）
  if (forceDim != null) {
    final fi = candidates.indexWhere((d) => d.dim == forceDim);
    if (fi > 0) candidates.insert(0, candidates.removeAt(fi));
  }

  final hasScored = candidates.any((d) => d.avg != null);
  // 指定板块时不走冷启动门：用户已明确要练什么，真空画像也能指定（短闭环修复⑥）
  if ((!hasScored && forceDim == null) || taggedPool.isEmpty) {
    // coldStart（Q10）：引导先完成一次即兴，直接给一道题
    // 角名：回落题带标签用其标签；否则有样本用最弱打分角，全新用户用固定第一角
    // 回落池同样排除实测题与刚练题（短闭环修复②）
    final fallback = [
      for (final t in topics)
        if (!assessmentTopicIds.contains(t.id) && !excludeIds.contains(t.id)) t
    ];
    final t = _pick(taggedPool, seed, skip) ??
        (fallback.isEmpty ? null : fallback[seed % fallback.length]);
    return Prescription(
      dim: t?.primaryDim ??
          (hasScored ? candidates.first.dim : kCapabilityDims.first),
      topic: t,
      focus: kDimFocus[t?.primaryDim] ?? kDimFocus[candidates.first.dim]!,
      weaknessText: weaknessTextFor(
          weaknesses, t?.primaryDim ?? candidates.first.dim),
      coldStart: true,
    );
  }

  // 最低分角优先；该角无题/无素材顺延下一候选角
  // 到期重练（Q3）：角内先选出期题，没有再用常规池
  Topic? pickDim(List<Topic> pool) {
    final due = [for (final t in pool) if (dueIds.contains(t.id)) t];
    return _pick(due, seed, skip) ?? _pick(pool, seed, skip);
  }

  for (final d in candidates) {
    if (d.avg == null && d.dim != forceDim) continue;
    // 吐字清晰 → 跟读素材（每日轮换，Q11/Q16）
    if (d.dim == '吐字清晰') {
      if (materials.isEmpty) continue;
      final pickM = dailyPick(materials, today);
      return Prescription(
        dim: d.dim,
        focus: kDimFocus[d.dim] ?? '',
        weaknessText: weaknessTextFor(weaknesses, d.dim),
        readMaterialId: pickM.id,
      );
    }
    // 表达流畅 → 4/3/2 重复讲，题目不限标签（流畅训练用任何题都行）
    final pool = d.dim == '表达流畅'
        ? taggedPool
        : [
            for (final t in taggedPool)
              if (t.primaryDim == d.dim) t
          ];
    final t = pickDim(pool);
    if (t != null) {
      return Prescription(
        dim: d.dim,
        topic: t,
        focus: kDimFocus[d.dim] ?? '',
        weaknessText: weaknessTextFor(weaknesses, d.dim),
        drill432: d.dim == '表达流畅',
        due: dueIds.contains(t.id),
      );
    }
  }
  // 打分角全无题：回落到全部标签题
  final t = _pick(taggedPool, seed, skip);
  return Prescription(
    dim: t?.primaryDim ?? kCapabilityDims.first,
    topic: t,
    focus: kDimFocus[t?.primaryDim] ?? '',
    weaknessText: weaknessTextFor(weaknesses, t?.primaryDim),
    coldStart: true,
  );
}
