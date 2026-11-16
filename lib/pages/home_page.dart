import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/materials.dart';
import '../data/providers.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final materials = ref.watch(materialsProvider);
    final stats = ref.watch(homeStatsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('言序'), actions: [
        IconButton(
            icon: const Icon(Icons.library_books),
            onPressed: () => context.go('/library')),
      ]),
      body: materials.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('素材加载失败: $e')),
        data: (all) {
          final pick = dailyPick(all, DateTime.now());
          return ListView(padding: const EdgeInsets.all(16), children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('今日推荐',
                          style: Theme.of(context).textTheme.labelMedium),
                      const SizedBox(height: 8),
                      Text(pick.title,
                          style: Theme.of(context).textTheme.headlineSmall),
                      Text(pick.author,
                          style: Theme.of(context).textTheme.bodySmall),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        icon: const Icon(Icons.play_arrow),
                        label: const Text('开始跟读'),
                        onPressed: () => context.go('/read/${pick.id}'),
                      ),
                    ]),
              ),
            ),
            const SizedBox(height: 12),
            Row(children: [
              const Icon(Icons.local_fire_department, color: Colors.orange),
              const SizedBox(width: 4),
              Text('连续 ${stats.value?.streak ?? 0} 天'),
            ]),
            const SizedBox(height: 12),
            if (stats.value?.last != null)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.graphic_eq),
                  title: const Text('上次录音'),
                  subtitle: Text(_fmt(stats.value!.last!.createdAt)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () =>
                      context.go('/history/${stats.value!.last!.materialId}'),
                ),
              ),
          ]);
        },
      ),
    );
  }

  String _fmt(DateTime d) =>
      '${d.month}月${d.day}日 ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}
