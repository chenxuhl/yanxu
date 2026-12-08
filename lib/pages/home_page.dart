import 'package:flutter/material.dart';

import '../widgets/app_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:go_router/go_router.dart';

import '../data/db.dart';
import '../data/materials.dart';

import '../data/practice_progress.dart' show practiceDayKey;
import '../data/providers.dart';
import '../services/prescription.dart';
import '../widgets/app_colors.dart';
import '../widgets/app_typography.dart';
import '../widgets/motion.dart';

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  String? _filter; // null = 全部
  // 分类色统一走 context.palette.categoryOf（此前本页复制了一份色表且默认绿与主色不同）

  @override
  Widget build(BuildContext context) {
    final materials = ref.watch(materialsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('言序'),
        actions: [
          IconButton(
            icon: AppIcon(AppIcons.note),
            tooltip: '全部录音',
            onPressed: () => context.push('/recordings'),
          ),
          IconButton(
            icon: AppIcon(AppIcons.sliders),
            tooltip: '设置',
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: materials.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('素材加载失败: $e')),
        data: (all) {
          final clicks =
              ref.watch(materialStatsProvider).valueOrNull ??
              const <String, MaterialStat>{};
          final recCounts =
              ref.watch(recordingCountsProvider).valueOrNull ??
              const <String, int>{};
          final ordered = sortByClicks(all, clicks);
          final rx = ref.watch(prescriptionProvider);
          return ListView(
            // 呼吸节奏：页面边 16、上下留 8/24、区块间 16（全局统一）
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              // 处方卡（GLOSSARY Q9/Q11）：第一张卡，按画像选「今天练什么」；
              // 吐字角最弱时它就是跟读素材卡，跟读日常入口走瀑布流素材
              _prescriptionCard(context, rx, all),
              const SizedBox(height: 12),
              // 真实排练入口（GLOSSARY「真实排练」）：用户有真事要讲时优先于处方
              _rehearsalCard(context),
              const SizedBox(height: 20),
              // 进度卡（GLOSSARY）：处方下方回顾「练得怎样」——
              // 连续天数/本周次数/累计开口；从未练过不亮卡（零态不灭火）
              _progressCard(context),
              const SizedBox(height: 20),
              // 分类筛选
              SizedBox(
                height: 40,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _chip('全部', null),
                    for (final c in _categoriesOf(all)) _chip(c, c),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _waterfall(context, _filtered(ordered), clicks, recCounts),
            ],
          );
        },
      ),
    );
  }

  /// 真实排练入口卡：紧凑一行式，与处方卡（大卡）视觉分层。
  Widget _rehearsalCard(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => context.push('/rehearsal'),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              AppIcon(
                AppIcons.forum,
                size: 20,
                color: context.palette.primary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '我有事要讲',
                      style: AppTypography.body
                          .copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '排练明天的汇报、发言、难开口的话',
                      style: AppTypography.caption
                          .copyWith(color: context.palette.hint),
                    ),
                  ],
                ),
              ),
              AppIcon(AppIcons.chevronRight, size: 18),
            ],
          ),
        ),
      ),
    );
  }

  /// 进度卡（GLOSSARY）：连续天数 + 本周周历圆点 + 当月练习热力格
  /// （2026-12-08 热力化：数据可视化语言，深浅 = 当日开口分钟）。
  Widget _progressCard(BuildContext context) {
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
      return Container(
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
      return Container(
        width: 18,
        height: 18,
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: c,
          borderRadius: BorderRadius.circular(5),
          border: isToday ? Border.all(color: palette.ink, width: 1.2) : null,
        ),
      );
    }

    final first = DateTime(today.year, today.month, 1);
    final daysInMonth = DateTime(today.year, today.month + 1, 0).day;
    final gridRows = <Widget>[];
    var row = <Widget>[
      for (var i = 0; i < first.weekday - 1; i++) const SizedBox(width: 22),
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
        row.add(const SizedBox(width: 22));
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
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [for (var i = 0; i < 7; i++) weekCircle(i)],
            ),
            const SizedBox(height: 16),
            Text(
              '${today.month} 月练习日历 · 深浅 = 当日开口分钟',
              style: AppTypography.caption.copyWith(color: hint),
            ),
            const SizedBox(height: 8),
            Center(child: Column(children: gridRows)),
          ],
        ),
      ),
    );
  }

  /// 处方卡（GLOSSARY Q5/Q8/Q9/Q10）：练哪个板块、哪道题/哪篇跟读、练前重点；可跳过。
  Widget _prescriptionCard(
    BuildContext context,
    AsyncValue<Prescription> rx,
    List<Material2> all,
  ) {
    return rx.when(
      loading: () => const Card(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: SizedBox(
            height: 20,
            width: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      ),
      error: (_, __) => const SizedBox.shrink(),
      data: (rx) {
        final t = rx.topic;
        final readM = rx.readMaterialId == null
            ? null
            : materialById(all, rx.readMaterialId!);
        final title = readM?.title ?? t?.title ?? '题库为空，先到设置检查素材';
        // 冷启动：第一步是自选一题（跳即兴列表），不直塞会话页（与画像页空态按钮一致）
        final go = readM != null
            ? () => context.push('/read/${readM.id}')
            : rx.coldStart
            ? () => context.push('/topics')
            : t == null
            ? null
            : () => context.push(
                '/topic-session/${t.id}',
                extra: rx.drill432 ? 'drill432' : null,
              );
        return Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: go,
            child: Container(
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: context.palette.primary, width: 3),
                ),
              ),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      AppIcon(
                        AppIcons.checkCircle,
                        size: 15,
                        color: context.palette.primary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '今日处方',
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(
                              color: context.palette.primary,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                      const Spacer(),
                      if (rx.due)
                        Container(
                          margin: const EdgeInsets.only(right: 6),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: context.palette.warn.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '到期重练',
                            style: AppTypography.caption.copyWith(
                              fontWeight: FontWeight.w600,
                              color: context.palette.warnText,
                            ),
                          ),
                        ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: context.palette.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          rx.drill432 ? '重复讲 4/3/2' : rx.dim,
                          style: AppTypography.caption.copyWith(
                            fontWeight: FontWeight.w600,
                            color: context.palette.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (rx.coldStart)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(
                        '先完成一次即兴挑战，建立能力画像',
                        style: AppTypography.caption.copyWith(
                          color: context.palette.hint,
                        ),
                      ),
                    ),
                  Text(title, style: AppTypography.serifLead),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      AppIcon(
                        AppIcons.target,
                        size: 13,
                        color: context.palette.hint,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          '练前重点：${rx.focus}',
                          style: AppTypography.caption.copyWith(
                            color: context.palette.hint,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      FilledButton(
                        onPressed: go,
                        // 短板闭环：画像空时把第一步说白（跳即兴 tab 自己选题）
                        child: Text(
                          readM != null
                              ? '去跟读'
                              : rx.coldStart
                              ? '开始第一次挑战'
                              : (rx.drill432 ? '开始重复讲' : '开始练习'),
                        ),
                      ),
                      const Spacer(),
                      if (readM == null)
                        TextButton(
                          // 跳过（Q5）：同板块换下一道候选题，不持久化
                          onPressed: () => ref
                              .read(prescriptionSkipProvider.notifier)
                              .state++,
                          child: const Text('换一题'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  List<String> _categoriesOf(List<Material2> all) =>
      all.map((m) => m.category).where((c) => c.isNotEmpty).toSet().toList();

  List<Material2> _filtered(List<Material2> ordered) => _filter == null
      ? ordered
      : ordered.where((m) => m.category == _filter).toList();

  Widget _chip(String label, String? value) {
    final selected = _filter == value;
    final color = context.palette.categoryOf(value);
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: AnimatedScale(
        scale: selected ? 1.05 : 1.0,
        duration: motionOf(context, base: 150),
        curve: Curves.easeOut,
        child: FilterChip(
          label: Text(label),
          selected: selected,
          showCheckmark: false,
          selectedColor: color.withValues(alpha: 0.15),
          checkmarkColor: color,
          labelStyle: TextStyle(
            color: selected ? color : null,
            fontWeight: selected ? FontWeight.w600 : null,
          ),
          onSelected: (_) => setState(() => _filter = value),
        ),
      ),
    );
  }

  /// 两列瀑布流：懒加载 masonry——只构建可视区附近的卡片，
  /// 替代此前 108 卡一次性全构建（首页流畅度的主要元凶）。
  Widget _waterfall(
    BuildContext context,
    List<Material2> all,
    Map<String, MaterialStat> clicks,
    Map<String, int> recCounts,
  ) {
    return MasonryGridView.count(
      crossAxisCount: 2,
      // 卡间距统一 8（此前 grid 4 + 卡 margin 4 叠成假 8，现只由 grid 负责）
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: all.length,
      itemBuilder: (_, i) => _card(context, all[i], recCounts[all[i].id] ?? 0),
    );
  }

  Widget _card(BuildContext context, Material2 m, int recs) {
    final preview = m.body.replaceAll('\n', ' ');
    final clip = preview.length > 42 ? '${preview.substring(0, 42)}…' : preview;
    final accent = context.palette.categoryOf(m.category);
    return _PressableCard(
      onTap: () => context.push('/read/${m.id}'),
      child: Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 分类圆点（原 4px 色条：满卡片边缘的重复装饰条是 AI 槽点）
              Row(
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: accent,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    m.author.isEmpty
                        ? m.category
                        : '${m.category} · ${m.author}',
                    style: AppTypography.meta.copyWith(
                      color: Theme.of(context).hintColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Text(
                m.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                // 排版轮：去衬线（系统回退伪粗），两行放全标题
                style: AppTypography.listTitle,
              ),
              const SizedBox(height: 8),
              Text(
                clip,
                style: AppTypography.body.copyWith(
                  color: Theme.of(context).colorScheme.onSurface
                      .withValues(alpha: 0.75),
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              // 角标：录音条数胶囊
              if (recs > 0) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppIcon(AppIcons.waveform, size: 11, color: accent),
                      const SizedBox(width: 3),
                      Text(
                        '$recs 条录音',
                        style: AppTypography.caption.copyWith(
                          color: accent,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 按压缩放卡片：0.97 缩放 + 130ms 弹性，触摸即时反馈（丝滑感）。
class _PressableCard extends StatefulWidget {
  final VoidCallback onTap;
  final Widget child;
  const _PressableCard({required this.onTap, required this.child});

  @override
  State<_PressableCard> createState() => _PressableCardState();
}

class _PressableCardState extends State<_PressableCard> {
  bool _down = false;
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? 0.97 : 1.0,
        duration: motionOf(context, base: 130),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}
