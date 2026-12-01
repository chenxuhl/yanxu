import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:drift/drift.dart' show Value;

import '../data/db.dart';
import '../data/providers.dart';
import '../data/topics.dart' show Topic;
import '../services/siliconflow.dart';
import '../widgets/app_colors.dart';
import '../widgets/app_typography.dart';
import '../widgets/show_err.dart';

/// 话题列表：静态题库 + 用户生成题合并展示（生成题带徽标可删）。
/// 「AI 生成新话题」按当前分类现场出 5 道入库。
class TopicsPage extends ConsumerStatefulWidget {
  const TopicsPage({super.key});

  @override
  ConsumerState<TopicsPage> createState() => _TopicsPageState();
}

class _TopicsPageState extends ConsumerState<TopicsPage> {
  String? _filter;
  bool _generating = false;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final topics = ref.watch(topicsProvider);
    final customAsync = ref.watch(customTopicsProvider);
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
          final customs = customAsync.valueOrNull ?? const <CustomTopic>[];
          // 合并：生成题转 Topic 视图（isGenerated 按 id 前缀识别），生成在前新鲜优先
          final customsAsTopic = customs
              .map((c) => Topic(
                    id: c.id,
                    category: c.category,
                    title: c.title,
                    timeLimitSec: c.timeLimitSec,
                    hint: c.hint,
                  ))
              .toList();
          final merged = [...customsAsTopic, ...all];
          final generatedIds = customs.map((c) => c.id).toSet();
          final shown = (_filter == null
                  ? merged
                  : merged.where((t) => t.category == _filter))
              .where((t) =>
                  _query.isEmpty || t.title.contains(_query))
              .toList();
          return Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: TextField(
                onChanged: (v) => setState(() => _query = v.trim()),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: '搜话题…（重练某道题不用翻列表）',
                  prefixIcon: const Icon(Icons.search, size: 20),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
            _WeaknessCard(profile: ref.watch(weaknessProfileProvider)),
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
                        final isCustom = generatedIds.contains(t.id);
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
                                '${t.category} | ${t.timeLimitSec ~/ 60} 分钟'
                                '${n > 0 ? ' | 已练 $n 次' : ''}',
                                style: TextStyle(
                                    fontSize: 12, color: AppColors.hint)),
                            // 生成题徽标 + 长按删除（静态题无此交互）
                            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                              if (isCustom)
                                GestureDetector(
                                  onTap: () => _deleteCustom(t.id),
                                  child: const Icon(Icons.delete_outline,
                                      size: 18, color: AppColors.hint),
                                ),
                              if (isCustom)
                                const SizedBox(width: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                    isCustom ? 'AI 生成' : t.category,
                                    style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: accent)),
                              ),
                              const SizedBox(width: 4),
                              const Icon(Icons.chevron_right, size: 18),
                            ]),
                            onTap: () => context.push('/topic-session/${t.id}'),
                          ),
                        );
                      },
                    ),
            ),
            // AI 生成新话题
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  icon: _generating
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.auto_awesome),
                  label: Text(_generating ? '生成中…' : 'AI 生成新话题（按当前分类）'),
                  onPressed: _generating ? null : _generateTopics,
                ),
              ),
            ),
          ]);
        },
      ),
    );
  }

  /// 按当前分类（无筛选则取全部第一类）现场生成 5 道入库。
  Future<void> _generateTopics() async {
    final key = await siliconflowKey();
    if (key == null || key.isEmpty) {
      if (mounted) {
        showErr(context, Exception('未配置 API key，请先到设置页填写'));
      }
      return;
    }
    final all = ref.read(topicsProvider).valueOrNull ?? [];
    final category = _filter ?? (all.isNotEmpty ? all.first.category : '时事观点');
    setState(() => _generating = true);
    try {
      final raw = await SiliconFlowTopicGen(key)
          .generate(category: category, count: 5);
      final db = ref.read(dbProvider);
      final now = DateTime.now();
      var added = 0;
      for (var i = 0; i < raw.length; i++) {
        final id = 'gen-$category-${now.millisecondsSinceEpoch}-$i';
        await db.addCustomTopic(CustomTopicsCompanion.insert(
          id: id,
          category: category,
          title: raw[i]['title'] as String,
          timeLimitSec: raw[i]['timeLimitSec'] as int,
          hint: Value(raw[i]['hint'] as String?),
          createdAt: now,
        ));
        added++;
      }
      ref.invalidate(customTopicsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('已生成 $added 道「$category」话题')));
    } catch (e) {
      if (mounted) showErr(context, e);
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  Future<void> _deleteCustom(String id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除生成话题'),
        content: const Text('仅删除话题，不影响已练记录。确定吗？'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('删除')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await ref.read(dbProvider).deleteCustomTopic(id);
    ref.invalidate(customTopicsProvider);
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

/// Q2 弱点画像卡（GLOSSARY）：跨题聚合的共性短板 chips。
/// 无画像（数据不足/无 key）整卡不渲染；加载中显示骨架占位。
class _WeaknessCard extends StatelessWidget {
  final AsyncValue<List<String>?> profile;
  const _WeaknessCard({required this.profile});

  @override
  Widget build(BuildContext context) {
    final w = profile.valueOrNull;
    if (w == null || w.isEmpty) return const SizedBox.shrink();
    final accent = Theme.of(context).colorScheme.primary;
    // 与全页同一种表面语言：Card（此前是全宽色带，第三种皮）
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.track_changes, size: 14, color: accent),
            const SizedBox(width: 6),
            Text('你的共性弱点（AI 从历次建议中归纳）',
                style: AppTypography.caption.copyWith(
                    fontWeight: FontWeight.w600, color: accent)),
          ]),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final item in w)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(item, style: AppTypography.body),
                ),
            ],
          ),
        ]),
      ),
    );
  }
}
