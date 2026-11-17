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
              // 今日推荐
              Card(
                child: Padding(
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
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(
        label: Text(label),
        selected: selected,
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
    return GestureDetector(
      onTap: () => context.push('/read/${m.id}'),
      child: Card(
        margin: const EdgeInsets.all(4),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(m.title,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text(m.author,
                  style: TextStyle(
                      fontSize: 12, color: Theme.of(context).hintColor)),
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
                    Icon(Icons.menu_book,
                        size: 12, color: Theme.of(context).hintColor),
                    const SizedBox(width: 3),
                    Text('读过 $clicks 次',
                        style: TextStyle(
                            fontSize: 11,
                            color: Theme.of(context).hintColor)),
                    const SizedBox(width: 8),
                  ],
                  if (recs > 0) ...[
                    Icon(Icons.graphic_eq,
                        size: 12, color: Theme.of(context).hintColor),
                    const SizedBox(width: 3),
                    Text('$recs 条录音',
                        style: TextStyle(
                            fontSize: 11,
                            color: Theme.of(context).hintColor)),
                  ],
                ]),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _fmt(DateTime d) =>
      '${d.month}月${d.day}日 ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}
