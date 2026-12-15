import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../widgets/app_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/materials.dart' show materialsProvider;
import '../data/practice_progress.dart';
import '../data/providers.dart';
import '../data/weakness_status.dart';
import '../services/ability_profile.dart';
import '../services/prescription.dart';
import '../services/review_result.dart';
import '../services/weakness_profile.dart' show WeaknessEntry;
import '../widgets/app_colors.dart';
import '../widgets/app_typography.dart';
import '../widgets/radar_painter.dart';
import 'topic_session_page.dart' show TopicSessionArgs;

/// 能力画像页（GLOSSARY Q12/Q14）：六角雷达 + 打分四角明细 + 短板。
/// 客观两角（吐字/流畅）待 v0.12/v0.13 本地测量落地后点亮。
class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(abilityProfileProvider);
    final weaknesses = ref.watch(weaknessProfileV2Provider);
    // 状态判定数据源（T4，#31）：各板块评审序列——loading 中按空序列
    // （无状态行），不阻塞短板卡本身渲染
    final dimReviews = ref.watch(weaknessDimReviewsProvider).valueOrNull ??
        const <String, List<ReviewResult>>{};
    return Scaffold(
      appBar: AppBar(title: const Text('能力画像')),
      body: profile.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('画像加载失败: $e')),
        data: (p) {
          if (!p.hasData) {
            return Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                // 空态即预告：虚线六角 + 六个角的名称——「将来长这样」
                CustomPaint(
                  painter: _EmptyRadarPainter(context.palette),
                  size: const Size(230, 230),
                ),
                const SizedBox(height: 20),
                Text('先完成一次即兴挑战，\n六边形会随练习慢慢长出来',
                    textAlign: TextAlign.center,
                    style: AppTypography.body
                        .copyWith(color: context.palette.hint, height: 1.8)),
                const SizedBox(height: 16),
                // 短板闭环：把空态文案变成可点的第一步
                FilledButton.icon(
                  icon: AppIcon(AppIcons.mic, size: 18),
                  label: const Text('开始第一次挑战'),
                  onPressed: () => context.push('/topics'),
                ),
              ]),
            );
          }
          final values = {for (final d in kRadarDims) d: p.dims[d]!.avg};
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 20, 8, 8),
                  child: RadarChart(values: values),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
                child: Text('表达流畅由录音自动测量；吐字清晰为近似值（跟读转写比对）',
                    style: AppTypography.caption.copyWith(color: context.palette.hint)),
              ),
              const SizedBox(height: 8),
              // 六角全渲染：客观两角（吐字/流畅）已测量的也显示分数行
              for (final d in kRadarDims)
                _dimRow(context, ref, p.dims[d]!, _trainable(ref, d)),
              // 质量趋势（v0.18 grilling 定案）：够格维度一句话结论，
              // 全沉默则不亮卡（零态不灭火）
              _trendCard(context, ref),
              weaknesses.when(
                loading: () => const SizedBox.shrink(),
                error: (_, __) => const SizedBox.shrink(),
                data: (w) =>
                    (w == null || w.isEmpty)
                        ? const SizedBox.shrink()
                        : _weakCard(w, dimReviews, context),
              ),
              const SizedBox(height: 20),
              // 进度卡（GLOSSARY）：练习痕迹收尾——连续天数/周历/当月热力；
              // 从未练过不亮卡（零态不灭火）。2026-12-09 自首页迁入（用户拍板）
              _progressCard(context, ref),
            ],
          );
        },
      ),
    );
  }

    /// 进度卡（GLOSSARY）：连续天数 + 本周周历圆点 + 当月练习热力格。
  /// 2026-12-09 自首页迁入并重排：周历与月历统一 7 列 Expanded 网格、
  /// 月历格随列宽放大（GitHub 热力风格）——消除首页窄居中的两侧空白。
  Widget _progressCard(BuildContext context, WidgetRef ref) {
    final pp = ref.watch(practiceProgressProvider).valueOrNull;
    if (pp == null || pp.totalSec == 0) return const SizedBox.shrink();
    final palette = context.palette;
    final hint = Theme.of(context).hintColor;
    final today = DateTime.now();
    final todayKey = practiceDayKey(today);
    final weekStart = DateTime(today.year, today.month, today.day)
        .subtract(Duration(days: today.weekday - 1));
    const weekLabels = ['一', '二', '三', '四', '五', '六', '日'];

    Widget weekCircle(int i) {
      final d = weekStart.add(Duration(days: i));
      final key = practiceDayKey(d);
      final practiced = pp.practicedOn(key);
      final isFuture = d.isAfter(today);
      final isToday = key == todayKey;
      return Expanded(
        child: Center(
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: practiced
                  ? palette.primary
                  : (isFuture ? Colors.transparent : palette.desk),
              shape: BoxShape.circle,
              border: isToday && !practiced
                  ? Border.all(color: palette.primary, width: 1.5)
                  : null,
            ),
            alignment: Alignment.center,
            child: Text(
              weekLabels[i],
              style: AppTypography.caption.copyWith(
                color: practiced
                    ? palette.paper
                    : (isFuture ? palette.cardBorder : hint),
                fontWeight: practiced || isToday ? FontWeight.w600 : null,
              ),
            ),
          ),
        ),
      );
    }

    Widget heatCell(int day) {
      final key = practiceDayKey(DateTime(today.year, today.month, day));
      final m = pp.minutesOf(key);
      final isToday = key == todayKey;
      final c = m <= 0
          ? palette.cardBorder
          : m < 10
              ? palette.primary.withValues(alpha: 0.30)
              : m < 20
                  ? palette.primary.withValues(alpha: 0.60)
                  : palette.primary;
      return Expanded(
        child: AspectRatio(
          aspectRatio: 1,
          child: Container(
            margin: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: c,
              borderRadius: BorderRadius.circular(6),
              border:
                  isToday ? Border.all(color: palette.ink, width: 1.2) : null,
            ),
          ),
        ),
      );
    }

    final first = DateTime(today.year, today.month, 1);
    final daysInMonth = DateTime(today.year, today.month + 1, 0).day;
    final gridRows = <Widget>[];
    var row = <Widget>[
      for (var i = 0; i < first.weekday - 1; i++) const Expanded(child: SizedBox()),
    ];
    for (var day = 1; day <= daysInMonth; day++) {
      row.add(heatCell(day));
      if (row.length == 7) {
        gridRows.add(Row(children: List.of(row)));
        row = [];
      }
    }
    if (row.isNotEmpty) {
      while (row.length < 7) {
        row.add(const Expanded(child: SizedBox()));
      }
      gridRows.add(Row(children: List.of(row)));
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              AppIcon(AppIcons.trendingUp, size: 15, color: palette.fire),
              const SizedBox(width: 6),
              Text('${pp.streakDays} 天',
                  style: AppTypography.listTitle
                      .copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(width: 6),
              Text('连续练习',
                  style: AppTypography.caption.copyWith(color: hint)),
              const Spacer(),
              Text('累计 ${pp.minutes} 分钟',
                  style: AppTypography.caption.copyWith(color: hint)),
            ]),
            const SizedBox(height: 16),
            Row(children: [for (var i = 0; i < 7; i++) weekCircle(i)]),
            const SizedBox(height: 16),
            Text(
              '${today.month} 月练习日历 · 深浅 = 当日开口分钟',
              style: AppTypography.caption.copyWith(color: hint),
            ),
            const SizedBox(height: 8),
            Column(children: gridRows),
          ],
        ),
      ),
    );
  }

  /// 板块可指定训练？（跟「接下来」卡同一套池子规则：有标签题/有跟读素材）
  bool _trainable(WidgetRef ref, String dim) {
    final topics = ref.watch(allTopicsProvider).valueOrNull ?? const [];
    final assess =
        ref.watch(assessmentTopicIdsProvider).valueOrNull ?? const <String>{};
    if (dim == '吐字清晰') {
      return (ref.watch(materialsProvider).valueOrNull ?? const []).isNotEmpty;
    }
    return topics.any((t) =>
        t.primaryDim != null &&
        !assess.contains(t.id) &&
        (dim == '表达流畅' || t.primaryDim == dim));
  }

  /// 短板行「练这个」＝ 处方(指定板块) 的参数化调用（GLOSSARY 处方），直达会话页。
  /// #30：v2 短板清单随行传入——用户点的正是该板块短板，练前重点带回它。
  Future<void> _train(BuildContext context, WidgetRef ref, String dim) async {
    final topics = await ref.read(allTopicsProvider.future);
    final mats = await ref.read(materialsProvider.future);
    final profile = await ref.read(abilityProfileProvider.future);
    final db = ref.read(dbProvider);
    final now = DateTime.now();
    final rx = prescribe(
        profile: profile,
        topics: topics,
        materials: mats,
        dueIds: dueTopicIds(await db.allAttempts(), now),
        assessmentTopicIds: await ref.read(assessmentTopicIdsProvider.future),
        forceDim: dim,
        weaknesses: ref.read(weaknessProfileV2Provider).valueOrNull,
        now: now);
    if (!context.mounted) return;
    if (rx.readMaterialId != null) {
      context.push('/read/${rx.readMaterialId}');
    } else if (rx.topic != null) {
      context.push('/topic-session/${rx.topic!.id}',
          extra: TopicSessionArgs(
            drill432: rx.drill432,
            weaknessText: rx.weaknessText,
          ));
    }
  }

  Widget _dimRow(
      BuildContext context, WidgetRef ref, DimProfile d, bool trainable) {
    final avg = d.avg;
    return Card(
      margin: const EdgeInsets.only(top: 8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(children: [
          SizedBox(
              width: 64,
              child: Text(d.dim, style: AppTypography.listTitle)),
          const SizedBox(width: 8),
          Expanded(
            child: Stack(children: [
              Container(
                height: 6,
                decoration: BoxDecoration(
                  color: context.palette.cardBorder,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              FractionallySizedBox(
                widthFactor: avg == null ? 0 : (avg / 10).clamp(0, 1),
                child: Container(
                  height: 6,
                  decoration: BoxDecoration(
                    color: context.palette.primary,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ]),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 84,
            child: Text(
              avg == null
                  ? '暂无评分'
                  : '${avg.toStringAsFixed(1)} 分 · ${d.samples} 次',
              textAlign: TextAlign.right,
              style: AppTypography.caption.copyWith(color: context.palette.hint),
            ),
          ),
          // 短板闭环：短板从只读变可操作——仍由处方可题，只是指定了板块
          if (trainable)
            SizedBox(
              width: 64,
              child: TextButton(
                style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 32),
                    textStyle: AppTypography.body),
                onPressed: () => _train(context, ref, d.dim),
                child: const Text('练这个')),
            ),
        ]),
      ),
    );
  }

  /// 质量趋势卡（v0.18 grilling 定案）：每维一句「近5次均分 X，比之前 ±Y」，
  /// 仅够格维度（qualityTrend 已滤），全沉默则不亮卡。
  Widget _trendCard(BuildContext context, WidgetRef ref) {
    final trends = ref.watch(qualityTrendProvider);
    return trends.when(
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
      data: (list) => list.isEmpty
          ? const SizedBox.shrink()
          : Card(
              margin: const EdgeInsets.only(top: 8),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('质量趋势',
                          style: AppTypography.caption
                              .copyWith(color: context.palette.hint)),
                      for (final t in list)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Row(children: [
                            SizedBox(
                                width: 64,
                                child: Text(t.dim,
                                    style: AppTypography.listTitle)),
                            const SizedBox(width: 8),
                            Text('近5次均分 ${t.recentAvg.toStringAsFixed(1)}',
                                style: AppTypography.body
                                    .copyWith(color: context.palette.ink)),
                            const SizedBox(width: 8),
                            Text(
                              _deltaLabel(t.delta),
                              style: AppTypography.body.copyWith(
                                  color: t.delta > 0.05
                                      ? context.palette.goodText
                                      : t.delta < -0.05
                                          ? context.palette.dangerText
                                          : context.palette.hint),
                            ),
                          ]),
                        ),
                    ]),
              ),
            ),
    );
  }

  String _deltaLabel(double d) => d > 0.05
      ? '比之前 +${d.toStringAsFixed(1)}'
      : d < -0.05
          ? '比之前 ${d.toStringAsFixed(1)}'
          : '与之前持平';

  /// 短板卡（v2 结构化条目，T4，#31）：每条短板按 id 查状态——
  /// null 保持警示色无状态行；在好转加事实文案；已改善卡变绿 + 打勾。
  /// 状态每次构建时算（不持久化）：已改善保留到下次聚类重算，
  /// 重算后不在清单就走（GLOSSARY「短板」时间维度与状态判定段）。
  Widget _weakCard(List<WeaknessEntry> w,
      Map<String, List<ReviewResult>> dimReviews, BuildContext context) {
    // 卡片化（用户定案 2026-12-08）：每条短板独立一张警示色卡，
    // 左侧色条 + 淡底，从同色系卡片中跳出来。
    final statuses = {
      for (final e in w)
        e.id: weaknessStatus(
            weaknessId: e.id,
            dim: e.dim,
            reviews: dimReviews[e.dim] ?? const <ReviewResult>[]),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 14, 4, 0),
          child: Row(children: [
            AppIcon(AppIcons.target, size: 15, color: context.palette.warnText),
            const SizedBox(width: 6),
            Text('你的短板',
                style: AppTypography.body
                    .copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(width: 6),
            Expanded(
              child: Text('AI 从历次建议中归纳',
                  style: AppTypography.caption
                      .copyWith(color: context.palette.hint)),
            ),
          ]),
        ),
        for (final e in w) _weakEntryCard(e, statuses[e.id], context),
      ],
    );
  }

  /// 单条短板卡：状态行渲染事实文案（在好转），已改善态整卡换
  /// 正向色 + 打勾（good/goodText，attempt_library「在进步」同语义色）。
  Widget _weakEntryCard(
      WeaknessEntry e, WeaknessStatus? status, BuildContext context) {
    final palette = context.palette;
    final resolved = status?.trend == WeaknessTrend.resolved;
    final accent = resolved ? palette.good : palette.warn;
    return Card(
      margin: const EdgeInsets.only(top: 8),
      clipBehavior: Clip.antiAlias,
      child: Container(
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(
              color: accent,
              width: 3,
            ),
          ),
          color: accent.withValues(alpha: 0.10),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              if (resolved) ...[
                AppIcon(AppIcons.checkCircle, size: 16, color: palette.good),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: Text(e.text,
                    style: AppTypography.body.copyWith(height: 1.45)),
              ),
            ]),
            if (status != null) ...[
              const SizedBox(height: 4),
              Text(
                resolved
                    ? '最近 ${status.window} 次都没再出现，已改善'
                    : '最近 ${status.window} 次里 ${status.missed} 次没再出现',
                style: AppTypography.caption.copyWith(color: palette.goodText),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 空态雷达占位：虚线六角 + 六个角的灰字名称——「这就是将来的形状」。
class _EmptyRadarPainter extends CustomPainter {
  final AppPalette palette;
  _EmptyRadarPainter(this.palette);
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2 + 2);
    final radius = size.width / 2 - 44;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..color = palette.cardBorder
      ..strokeWidth = 1.5;

    Offset v(int i) {
      final a = -math.pi / 2 + 2 * math.pi * i / 6;
      return center + Offset(radius * math.cos(a), radius * math.sin(a));
    }

    // 虚线边：每 10px 画 5px 段
    for (var i = 0; i < 6; i++) {
      final a = v(i), b = v((i + 1) % 6);
      final len = (b - a).distance;
      final seg = 10;
      for (var d = 0.0; d < len; d += seg) {
        final e = d + 5 > len ? len : d + 5;
        canvas.drawLine(
            a + (b - a) * (d / len), a + (b - a) * (e / len), paint);
      }
    }
    // 角标签
    for (var i = 0; i < kRadarDims.length; i++) {
      final at =
          v(i) + Offset.fromDirection((v(i) - center).direction, 16);
      final tp = TextPainter(
        text: TextSpan(
            text: kRadarDims[i],
            style: AppTypography.caption.copyWith(color: palette.hint)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, at - Offset(tp.width / 2, tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(covariant _EmptyRadarPainter old) => false;
}
