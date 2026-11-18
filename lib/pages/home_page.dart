import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:go_router/go_router.dart';

import '../data/db.dart';
import '../data/materials.dart';
import '../data/providers.dart';
import '../data/topics.dart';

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  String? _filter; // null = 全部

  /// 分类主题色：chip 选中态与卡片色条共用，气质对齐内容
  static const _categoryColors = <String, Color>{
    '古文经典': Color(0xFF8D6E4C), // 赭石
    '童话故事': Color(0xFFF2994A), // 蜜橘
    '诗词歌赋': Color(0xFF2F8F83), // 青
    '散文随笔': Color(0xFF6B8E4E), // 茶绿
    '口播训练': Color(0xFF4A69BD), // 靛蓝
  };
  static const _defaultColor = Color(0xFF2E6E5B); // 与主种子色一致

  Color _colorOf(String? category) =>
      category == null ? _defaultColor : (_categoryColors[category] ?? _defaultColor);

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
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              // 今日推荐：整卡可点，渐变底 + 右上角分类徽章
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
                          _colorOf(pick.category).withValues(alpha: 0.18),
                          _colorOf(pick.category).withValues(alpha: 0.04),
                        ],
                      ),
                    ),
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(children: [
                              Icon(Icons.auto_awesome,
                                  size: 15,
                                  color: _colorOf(pick.category)),
                              const SizedBox(width: 4),
                              Text('今日推荐',
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelMedium
                                      ?.copyWith(
                                          color: _colorOf(pick.category),
                                          fontWeight: FontWeight.w600)),
                            ]),
                            Row(children: [
                              const Icon(Icons.local_fire_department,
                                  color: Colors.deepOrange, size: 16),
                              const SizedBox(width: 2),
                              Text('${stats.value?.streak ?? 0} 天',
                                  style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600)),
                            ]),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(pick.title,
                            style: Theme.of(context)
                                .textTheme
                                .headlineSmall
                                ?.copyWith(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 2),
                        Row(children: [
                          Text(pick.author,
                              style: Theme.of(context).textTheme.bodySmall),
                          const Spacer(),
                          // 阅读引导：整卡可点，箭头即语义
                          Icon(Icons.arrow_forward_rounded,
                              size: 18, color: _colorOf(pick.category)),
                        ]),
                      ],
                    ),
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
                      subtitle: Text(_fmt(stats.value!.last!.createdAt),
                          style: const TextStyle(fontSize: 12)),
                      trailing: const Icon(Icons.chevron_right, size: 20),
                      onTap: () => context
                          .push('/history/${stats.value!.last!.materialId}'),
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              // 即兴挑战入口：今日一题 + 全部话题
              ref.watch(topicsProvider).when(
                    loading: () => const SizedBox.shrink(),
                    error: (_, __) => const SizedBox.shrink(),
                    data: (topics) {
                      final t = dailyTopicPick(topics, DateTime.now());
                      return Card(
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => context.push('/topic-session/${t.id}'),
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(children: [
                                  const Icon(Icons.forum_outlined,
                                      size: 15, color: Color(0xFF4A69BD)),
                                  const SizedBox(width: 4),
                                  Text('即兴挑战',
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelMedium
                                          ?.copyWith(
                                              color: const Color(0xFF4A69BD),
                                              fontWeight: FontWeight.w600)),
                                  const Spacer(),
                                  Text('${t.category} · ${t.timeLimitSec ~/ 60} 分钟',
                                      style: TextStyle(
                                          fontSize: 12,
                                          color: Theme.of(context).hintColor)),
                                ]),
                                const SizedBox(height: 8),
                                Text(t.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700)),
                                const SizedBox(height: 8),
                                Row(children: [
                                  FilledButton.tonal(
                                    onPressed: () =>
                                        context.push('/topic-session/${t.id}'),
                                    child: const Text('开始挑战'),
                                  ),
                                  const SizedBox(width: 8),
                                  TextButton(
                                    onPressed: () => context.push('/topics'),
                                    child: const Text('全部话题',
                                        style: TextStyle(fontSize: 13)),
                                  ),
                                ]),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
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

  List<String> _categoriesOf(List<Material2> all) =>
      all.map((m) => m.category).where((c) => c.isNotEmpty).toSet().toList();

  List<Material2> _filtered(List<Material2> ordered) =>
      _filter == null ? ordered : ordered.where((m) => m.category == _filter).toList();

  Widget _chip(String label, String? value) {
    final selected = _filter == value;
    final color = _colorOf(value);
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: AnimatedScale(
        scale: selected ? 1.05 : 1.0,
        duration: const Duration(milliseconds: 150),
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
    final accent = _colorOf(m.category);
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
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w700)),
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

  String _fmt(DateTime d) =>
      '${d.month}月${d.day}日 ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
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
        duration: const Duration(milliseconds: 130),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}
