import 'package:flutter/material.dart';

import '../widgets/app_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:drift/drift.dart' show Value;

import '../data/db.dart';
import '../data/providers.dart';
import '../data/topics.dart' show Topic, kRehearsalCategory;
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
    final counts =
        ref.watch(attemptCountsProvider).valueOrNull ?? const <String, int>{};
    return Scaffold(
      appBar: AppBar(
        title: const Text('即兴话题'),
        actions: [
          // 实测入口（GLOSSARY Q17）：面试=考试，成绩不进画像
          IconButton(
            icon: AppIcon(AppIcons.school),
            tooltip: '实测（面试）',
            onPressed: () => context.push('/assessment'),
          ),
          // 生成入口收进顶栏：原先底部钉死的按钮行占 ~56px，还给列表
          // （设置全局只在跟读 tab 一处，避免每页重复）
          IconButton(
            icon: _generating
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : AppIcon(AppIcons.sparkle),
            tooltip: _generating ? '生成中…' : 'AI 生成新话题（按当前分类）',
            onPressed: _generating ? null : _generateTopics,
          ),
          IconButton(
            icon: AppIcon(AppIcons.note),
            tooltip: '挑战录音库',
            onPressed: () => context.push('/attempts-library'),
          ),
        ],
      ),
      body: topics.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('题库加载失败: $e')),
        data: (all) {
          // 真实排练题（GLOSSARY）不进练习列表：入口在首页「我有事要讲」，
          // 这里是训练题库；排练历史走录音库/会话历史
          final customs = (customAsync.valueOrNull ?? const <CustomTopic>[])
              .where((c) => c.category != kRehearsalCategory)
              .toList();
          // 合并：生成题转 Topic 视图（isGenerated 按 id 前缀识别），生成在前新鲜优先
          final customsAsTopic = customs
              .map(
                (c) => Topic(
                  id: c.id,
                  category: c.category,
                  title: c.title,
                  timeLimitSec: c.timeLimitSec,
                  hint: c.hint,
                  primaryDim: c.primaryDim,
                  subDims: c.subDims,
                ),
              )
              .toList();
          final merged = [...customsAsTopic, ...all];
          final generatedIds = customs.map((c) => c.id).toSet();
          final shown =
              (_filter == null
                      ? merged
                      : merged.where((t) => t.category == _filter))
                  .where((t) => _query.isEmpty || t.title.contains(_query))
                  .toList();
          return Column(
            children: [
              // 呼吸节奏：页面边 20 / 区块间 16 / 卡间距 12（呼吸感轮统一升一档）
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: TextField(
                  onChanged: (v) => setState(() => _query = v.trim()),
                  // 边框/底色走全局 inputDecorationTheme（audit P1-2）
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: '搜话题…（重练某道题不用翻列表）',
                    prefixIcon: AppIcon(AppIcons.search, size: 18),
                    prefixIconConstraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                    contentPadding: EdgeInsets.symmetric(vertical: 10),
                  ),
                ),
              ),
              // 短板卡移至画像页（Q12′：画像独立 tab）
              const SizedBox(height: 16),
              SizedBox(
                height: 38,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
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
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('该分类暂无话题'),
                            const SizedBox(height: 12),
                            FilledButton.tonal(
                              onPressed: () => setState(() => _filter = null),
                              child: const Text('看全部话题'),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                        itemCount: shown.length,
                        itemBuilder: (_, i) {
                          final t = shown[i];
                          final isCustom = generatedIds.contains(t.id);
                          final n = counts[t.id] ?? 0;
                          final accent = context.palette.categoryOf(t.category);
                          return Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            child: ListTile(
                              dense: true,
                              visualDensity: VisualDensity.compact,
                              title: Text(
                                t.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                // 排版轮：去衬线（系统回退伪粗），与首页卡题统一
                                style: AppTypography.listTitle,
                              ),
                              subtitle: Text(
                                '${t.timeLimitSec ~/ 60} 分钟'
                                '${n > 0 ? ' · 已练 $n 次' : ''}',
                                style: AppTypography.meta.copyWith(
                                  color: context.palette.hint,
                                ),
                              ),
                              // 生成题徽标 + 长按删除（静态题无此交互）
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (isCustom)
                                    GestureDetector(
                                      onTap: () => _deleteCustom(t.id),
                                      child: AppIcon(
                                        AppIcons.trash,
                                        size: 18,
                                        color: context.palette.hint,
                                      ),
                                    ),
                                  if (isCustom) const SizedBox(width: 4),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: accent.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      isCustom ? 'AI 生成' : t.category,
                                      style: AppTypography.caption.copyWith(
                                        fontWeight: FontWeight.w600,
                                        color: accent,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  AppIcon(AppIcons.chevronRight, size: 18),
                                ],
                              ),
                              onTap: () =>
                                  context.push('/topic-session/${t.id}'),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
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
        await db.addCustomTopic(
          CustomTopicsCompanion.insert(
            id: id,
            category: category,
            title: raw[i]['title'] as String,
            timeLimitSec: raw[i]['timeLimitSec'] as int,
            hint: Value(raw[i]['hint'] as String?),
            primaryDim: Value(raw[i]['primaryDim'] as String?),
            subDims: Value(raw[i]['subDims'] as String?),
            createdAt: now,
          ),
        );
        added++;
      }
      ref.invalidate(customTopicsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('已生成 $added 道「$category」话题')));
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
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await ref.read(dbProvider).deleteCustomTopic(id);
    ref.invalidate(customTopicsProvider);
  }

  Widget _chip(String label, String? value) {
    final selected = _filter == value;
    final color = context.palette.categoryOf(value);
    return Padding(
      padding: const EdgeInsets.only(right: 8),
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
    );
  }
}
