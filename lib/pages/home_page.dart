import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/db.dart';
import '../data/materials.dart';
import '../data/providers.dart';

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
            padding: const EdgeInsets.all(12),
            children: [
              // 今日推荐：分类色渐变底
              Card(
                clipBehavior: Clip.antiAlias,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        _colorOf(pick.category).withValues(alpha: 0.16),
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
                          Text('今日推荐',
                              style: Theme.of(context).textTheme.labelMedium),
                          Row(children: [
                            const Icon(Icons.local_fire_department,
                                color: Colors.orange, size: 18),
                            Text('${stats.value?.streak ?? 0} 天'),
                          ]),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(pick.title,
                          style: Theme.of(context).textTheme.headlineSmall),
                      Text(pick.author,
                          style: Theme.of(context).textTheme.bodySmall),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                            backgroundColor: _colorOf(pick.category)),
                        icon: const Icon(Icons.play_arrow),
                        label: const Text('开始跟读'),
                        onPressed: () => context.push('/read/${pick.id}'),
                      ),
                    ],
                  ),
                ),
              ),
              if (stats.value?.last != null)
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  leading: const Icon(Icons.graphic_eq),
                  title: const Text('上次录音', style: TextStyle(fontSize: 14)),
                  subtitle: Text(_fmt(stats.value!.last!.createdAt),
                      style: const TextStyle(fontSize: 12)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context
                      .push('/history/${stats.value!.last!.materialId}'),
                ),
              const Divider(height: 8),
              // 分类筛选
              SizedBox(
                height: 36,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _chip('全部', null),
                    for (final c in _categoriesOf(all)) _chip(c, c),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text('全部素材',
                    style: Theme.of(context).textTheme.labelMedium),
              ),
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
      child: FilterChip(
        label: Text(label),
        selected: selected,
        selectedColor: color.withValues(alpha: 0.18),
        checkmarkColor: color,
        labelStyle: TextStyle(
            color: selected ? color : null, fontWeight: selected ? FontWeight.w600 : null),
        showCheckmark: true,
        onSelected: (_) => setState(() => _filter = value),
      ),
    );
  }

  /// 两列瀑布流：按奇偶分列，卡片高度随内容自然错落。
  Widget _waterfall(BuildContext context, List<Material2> all,
      Map<String, MaterialStat> clicks, Map<String, int> recCounts) {
    final cols = [[], []];
    for (var i = 0; i < all.length; i++) {
      cols[i % 2].add(all[i]);
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final col in cols)
          Expanded(
            child: Column(
              children: [
                for (final m in col)
                  _card(context, m, clicks[m.id]?.openCount ?? 0,
                      recCounts[m.id] ?? 0)
              ],
            ),
          ),
      ],
    );
  }

  Widget _card(BuildContext context, Material2 m, int clicks, int recs) {
    final preview = m.body.replaceAll('\n', ' ');
    final clip = preview.length > 42 ? '${preview.substring(0, 42)}…' : preview;
    final accent = _colorOf(m.category);
    return GestureDetector(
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
                    Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                              child: Text(m.title,
                                  style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold))),
                          Icon(Icons.circle,
                              size: 8, color: accent.withValues(alpha: 0.6)),
                        ]),
                    const SizedBox(height: 4),
                    Text(m.author,
                        style: TextStyle(
                            fontSize: 12,
                            color: Theme.of(context).hintColor)),
                    const SizedBox(height: 8),
                    Text(clip,
                        style: const TextStyle(fontSize: 13, height: 1.5),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis),
                    // 角标行：点击次数 + 录音条数，让排序和产出可解释
                    if (clicks > 0 || recs > 0) ...[
                      const SizedBox(height: 6),
                      Row(children: [
                        if (clicks > 0) ...[
                          Icon(Icons.menu_book, size: 12, color: accent),
                          const SizedBox(width: 3),
                          Text('读过 $clicks 次',
                              style: TextStyle(fontSize: 11, color: accent)),
                          const SizedBox(width: 8),
                        ],
                        if (recs > 0) ...[
                          Icon(Icons.graphic_eq, size: 12, color: accent),
                          const SizedBox(width: 3),
                          Text('$recs 条录音',
                              style: TextStyle(fontSize: 11, color: accent)),
                        ],
                      ]),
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
