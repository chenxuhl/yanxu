import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/materials.dart';

class LibraryPage extends ConsumerWidget {
  const LibraryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final materials = ref.watch(materialsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('素材库')),
      body: materials.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('加载失败: $e')),
        data: (all) => ListView.builder(
          itemCount: all.length,
          itemBuilder: (_, i) {
            final m = all[i];
            return ListTile(
              title: Text(m.title),
              subtitle: Text(m.author),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/read/${m.id}'),
            );
          },
        ),
      ),
    );
  }
}
