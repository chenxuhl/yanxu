import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:go_router/go_router.dart';

import '../data/db.dart';
import '../data/materials.dart';
import '../data/paths.dart' show fmtDateTime;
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
  // 分类色统一走 AppColors.categoryOf（此前本页复制了一份色表且默认绿与主色不同）

  @override
  Widget build(BuildContext context) {
    final materials = ref.watch(materialsProvider);
    final stats = ref.watch(homeStatsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('言序'), actions: [
        IconButton(
          icon: const Icon(Icons.library_music),
          tooltip: '全部录音',
          onPressed: () => context.push('/recordings'),
        ),
        IconButton(
          icon: const Icon(Icons.settings_outlined),
          tooltip: '设置',
          onPressed: () => context.push('/settings'),
        ),
      ]),
      body: materials.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('素材加载失败: $e')),
        data: (all) {
          final pick = dailyPick(all, DateTime.now());
          final clicks = ref.watch(materialStatsProvider).valueOrNull ??
              const <String, MaterialStat>{};
          final recCounts = ref.watch(recordingCountsProvider).valueOrNull ??
              const <String, int>{};
          final ordered = sortByClicks(all, clicks);
          final rx = ref.watch(prescriptionProvider);
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            children: [
              // 处方卡（GLOSSARY Q9/Q11）：第一张卡，按画像选「今天练什么」
              _prescriptionCard(context, rx, all),
              const SizedBox(height: 8),
              // 今日跟读（Q11：跟读入口保留，原「今日推荐」降为次卡）
              Card(
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => context.push('/read/${pick.id}'),
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          AppColors.categoryOf(pick.category).withValues(alpha: 0.14),
                          AppColors.categoryOf(pick.category).withValues(alpha: 0.03),
                        ],
                      ),
                    ),
                    padding: const EdgeInsets.all(14),
                    child: Row(children: [
                      Icon(Icons.menu_book,
                          size: 16, color: AppColors.categoryOf(pick.category)),
                      const SizedBox(width: 6),
                      Text('今日跟读',
                          style: Theme.of(context)
                              .textTheme
                              .labelMedium
                              ?.copyWith(
                                  color: AppColors.categoryOf(pick.category),
                                  fontWeight: FontWeight.w600)),
                      const Spacer(),
                      const Icon(Icons.local_fire_department,
                          color: AppColors.fire, size: 15),
                      Text('${stats.value?.streak ?? 0} 天',
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w600)),
                      const SizedBox(width: 10),
                      Text(pick.title,
                          style: AppTypography.listTitle),
                      const SizedBox(width: 4),
                      Icon(Icons.arrow_forward_rounded,
                          size: 16, color: AppColors.categoryOf(pick.category)),
                    ]),
                  ),
                ),
              ),
              if (stats.value?.last != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Card(
                    child: ListTile(
                      dense: true,
                      shape: const RoundedRectangleBorder(
                          borderRadius: BorderRadius.all(Radius.circular(16))),
                      leading: const Icon(Icons.graphic_eq, size: 20),
                      title: const Text('上次录音',
                          style: TextStyle(fontSize: 14)),
                      subtitle: Text(fmtDateTime(stats.value!.last!.createdAt),
                          style: const TextStyle(fontSize: 12)),
                      trailing: const Icon(Icons.chevron_right, size: 20),
                      onTap: () => context
                          .push('/history/${stats.value!.last!.materialId}'),
                    ),
                  ),
                ),
              const SizedBox(height: 12),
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
              const SizedBox(height: 8),
              _waterfall(context, _filtered(ordered), clicks, recCounts),
            ],
          );
        },
      ),
    );
  }

  /// 处方卡（GLOSSARY Q5/Q8/Q9/Q10）：练哪个板块、哪道题/哪篇跟读、练前重点；可跳过。
  Widget _prescriptionCard(
      BuildContext context, AsyncValue<Prescription> rx, List<Material2> all) {
    return rx.when(
      loading: () => const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: SizedBox(
              height: 20,
              width: 20,
              child: CircularProgressIndicator(strokeWidth: 2)),
        ),
      ),
      error: (_, __) => const SizedBox.shrink(),
      data: (rx) {
        final t = rx.topic;
        final readM = rx.readMaterialId == null
            ? null
            : materialById(all, rx.readMaterialId!);
        final title = readM?.title ?? t?.title ?? '题库为空，先到设置检查素材';
        VoidCallback? go = readM != null
            ? () => context.push('/read/${readM.id}')
            : t == null
                ? null
                : () => context.push('/topic-session/${t.id}',
                    extra: rx.drill432 ? 'drill432' : null);
        return Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: go,
            child: Container(
              decoration: const BoxDecoration(
                border:
                    Border(top: BorderSide(color: AppColors.primary, width: 3)),
              ),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    const Icon(Icons.task_alt,
                        size: 15, color: AppColors.primary),
                    const SizedBox(width: 4),
                    Text('今日处方',
                        style: Theme.of(context)
                            .textTheme
                            .labelMedium
                            ?.copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w600)),
                    const Spacer(),
                    if (rx.due)
                      Container(
                        margin: const EdgeInsets.only(right: 6),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppColors.warn.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Text('到期重练',
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppColors.warn)),
                      ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(rx.drill432 ? '重复讲 4/3/2' : rx.dim,
                          style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primary)),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  if (rx.coldStart)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text('先完成一次即兴挑战，建立能力画像',
                          style: AppTypography.caption
                              .copyWith(color: AppColors.hint)),
                    ),
                  Text(title,
                      style: Theme.of(context)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Row(children: [
                    const Icon(Icons.my_location,
                        size: 13, color: AppColors.hint),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text('练前重点：${rx.focus}',
                          style: AppTypography.caption
                              .copyWith(color: AppColors.hint)),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  Row(children: [
                    FilledButton(
                      onPressed: go,
                      child: Text(readM != null
                          ? '去跟读'
                          : (rx.drill432 ? '开始重复讲' : '开始练习')),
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
                  ]),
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

  List<Material2> _filtered(List<Material2> ordered) =>
      _filter == null ? ordered : ordered.where((m) => m.category == _filter).toList();

  Widget _chip(String label, String? value) {
    final selected = _filter == value;
    final color = AppColors.categoryOf(value);
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: AnimatedScale(
        scale: selected ? 1.05 : 1.0,
        duration: motionOf(context, base: 150),
        curve: Curves.easeOut,
        child: FilterChip(
          label: Text(label),
          selected: selected,
          selectedColor: color.withValues(alpha: 0.15),
          checkmarkColor: color,
          labelStyle: TextStyle(
              color: selected ? color : null,
              fontWeight: selected ? FontWeight.w600 : null),
          showCheckmark: true,
          onSelected: (_) => setState(() => _filter = value),
        ),
      ),
    );
  }

  /// 两列瀑布流：懒加载 masonry——只构建可视区附近的卡片，
  /// 替代此前 108 卡一次性全构建（首页流畅度的主要元凶）。
  Widget _waterfall(BuildContext context, List<Material2> all,
      Map<String, MaterialStat> clicks, Map<String, int> recCounts) {
    return MasonryGridView.count(
      crossAxisCount: 2,
      mainAxisSpacing: 4,
      crossAxisSpacing: 4,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: all.length,
      itemBuilder: (_, i) => _card(context, all[i], recCounts[all[i].id] ?? 0),
    );
  }

  Widget _card(BuildContext context, Material2 m, int recs) {
    final preview = m.body.replaceAll('\n', ' ');
    final clip = preview.length > 42 ? '${preview.substring(0, 42)}…' : preview;
    final accent = AppColors.categoryOf(m.category);
    return _PressableCard(
      onTap: () => context.push('/read/${m.id}'),
      child: Card(
        margin: const EdgeInsets.all(4),
        clipBehavior: Clip.antiAlias,
        // IntrinsicHeight 让色条 stretch 拉满内容高（直接 stretch 在无界高度会 crash）
        child: IntrinsicHeight(
          child: Row(children: [
            // 分类色条：与筛选 chip 同色呼应
            Container(width: 4, color: accent),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(m.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        // 衬线卡题：书卷气落点（A 稿定案）
                        style: const TextStyle(
                            fontFamily: 'serif',
                            fontSize: 15,
                            fontWeight: FontWeight.w700)),
                    const SizedBox(height: 3),
                    Text(m.author,
                        style: TextStyle(
                            fontSize: 12,
                            color: Theme.of(context).hintColor)),
                    const SizedBox(height: 8),
                    Text(clip,
                        style: TextStyle(
                            fontSize: 13,
                            height: 1.5,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurface
                                .withValues(alpha: 0.75)),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis),
                    // 角标：录音条数胶囊
                    if (recs > 0) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.graphic_eq, size: 11, color: accent),
                          const SizedBox(width: 3),
                          Text('$recs 条录音',
                              style: TextStyle(
                                  fontSize: 11,
                                  color: accent,
                                  fontWeight: FontWeight.w600)),
                        ]),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ]),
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
