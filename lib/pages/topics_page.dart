import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/providers.dart';
import '../widgets/app_colors.dart';

/// 话题列表：分类筛选 + 「已练 N 次」角标。
class TopicsPage extends ConsumerStatefulWidget {
  const TopicsPage({super.key});

  @override
  ConsumerState<TopicsPage> createState() => _TopicsPageState();
}

class _TopicsPageState extends ConsumerState<TopicsPage> {
  String? _filter;

  @override
  Widget build(BuildContext context) {
    final topics = ref.watch(topicsProvider);
    final counts = ref.watch(attemptCountsProvider).valueOrNull ??
        const <String, int>{};
    return Scaffold(
      appBar: AppBar(
        title: const Text('即兴话题'),
        actions: [
          IconButton(
            icon: const Icon(Icons.library_music_outlined),
            tooltip: '挑战录音库',
            onPressed: () => context.push('/attempts-library'),
          ),
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: '设置',
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: topics.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('题库加载失败: $e')),
        data: (all) {
          final shown =
              _filter == null ? all : all.where((t) => t.category == _filter).toList();
          return Column(children: [
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  _chip('全部', null),
                  for (final c in all.map((t) => t.category).toSet())
                    _chip(c, c),
                ],
              ),
            ),
            Expanded(
              child: shown.isEmpty
                  ? Center(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const Text('该分类暂无话题'),
                      const SizedBox(height: 12),
                      FilledButton.tonal(
                          onPressed: () => setState(() => _filter = null),
                          child: const Text('看全部话题')),
                    ]))
                  : ListView.builder(
                      padding: const EdgeInsets.all(12),
                      itemCount: shown.length,
                      itemBuilder: (_, i) {
                        final t = shown[i];
                        final n = counts[t.id] ?? 0;
                        final accent = AppColors.categoryOf(t.category);
                        return Card(
                          child: ListTile(
                            title: Text(t.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 15, fontWeight: FontWeight.w600)),
                            subtitle: Text(
                                // 元数据分段：竖线分隔（Floor 10 禁中点串）
                                '${t.category} | ${t.timeLimitSec ~/ 60} 分钟'
                                '${n > 0 ? ' | 已练 $n 次' : ''}',
                                style: TextStyle(
                                    fontSize: 12, color: AppColors.hint)),
                            trailing: Icon(Icons.chevron_right,
                                size: 18, color: accent),
                            onTap: () => context.push('/topic-session/${t.id}'),
                          ),
                        );
                      },
                    ),
            ),
          ]);
        },
      ),
    );
  }

  Widget _chip(String label, String? value) {
    final selected = _filter == value;
    final color = AppColors.categoryOf(value);
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(
        label: Text(label),
        selected: selected,
        selectedColor: color.withValues(alpha: 0.15),
        checkmarkColor: color,
        labelStyle: TextStyle(
            color: selected ? color : null,
            fontWeight: selected ? FontWeight.w600 : null),
        onSelected: (_) => setState(() => _filter = value),
      ),
    );
  }
}
