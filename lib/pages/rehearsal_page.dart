import 'package:flutter/material.dart';

import '../widgets/app_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/db.dart';
import '../data/providers.dart';
import '../data/topics.dart';
import '../widgets/app_colors.dart';
import '../widgets/app_typography.dart';
import '../widgets/show_err.dart';

/// 真实排练入口页（GLOSSARY「真实排练」）：录入要讲的场合一句话，
/// 限时开录。复用即兴会话页全链路（录音/转写/评审/历史），
/// 评审走听众三问分支（category = 真实排练）。
/// 同一场合（标题相同）复用同一道题 → 重练历史串在一条线，便于对照进步。
class RehearsalPage extends ConsumerStatefulWidget {
  const RehearsalPage({super.key});

  @override
  ConsumerState<RehearsalPage> createState() => _RehearsalPageState();
}

class _RehearsalPageState extends ConsumerState<RehearsalPage> {
  final _titleCtl = TextEditingController();
  int _limitSec = 120;

  static const _limits = [(60, '1 分钟'), (120, '2 分钟'), (180, '3 分钟')];

  @override
  void dispose() {
    _titleCtl.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final title = _titleCtl.text.trim();
    if (title.isEmpty || title.length > 60) {
      showErr(context, Exception('用一句话描述场合（60 字内），如：明天向主管申请项目延期'));
      return;
    }
    try {
      final db = ref.read(dbProvider);
      // 同场合复用同题：标题相同即同一条排练线（历史可对照）
      final customs = await db.allCustomTopics();
      final exist = customs
          .where((c) => c.category == kRehearsalCategory && c.title == title)
          .firstOrNull;
      final id = exist?.id ??
          '$kRehearsalIdPrefix${DateTime.now().millisecondsSinceEpoch}';
      if (exist == null) {
        await db.addCustomTopic(CustomTopicsCompanion.insert(
          id: id,
          category: kRehearsalCategory,
          title: title,
          timeLimitSec: _limitSec,
          createdAt: DateTime.now(),
        ));
        ref.invalidate(customTopicsProvider); // allTopicsProvider 级联重算
      }
      if (!mounted) return;
      context.push('/topic-session/$id');
    } catch (e) {
      if (mounted) showErr(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('我有事要讲')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
        children: [
          Text(
            '把要讲的场合写成一句话，直接开录。评委会像听众一样问你：主张是什么、要他做什么、依据是什么。',
            style: AppTypography.body.copyWith(
              color: Theme.of(context).hintColor,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _titleCtl,
            maxLines: 2,
            maxLength: 60,
            autofocus: true,
            decoration: const InputDecoration(
              hintText: '例：明天向主管申请项目延期',
            ),
            style: AppTypography.body,
          ),
          const SizedBox(height: 8),
          Text('限时', style: AppTypography.body.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final (sec, label) in _limits)
                ChoiceChip(
                  label: Text(label),
                  selected: _limitSec == sec,
                  onSelected: (_) => setState(() => _limitSec = sec),
                ),
            ],
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              icon: AppIcon(AppIcons.mic, size: 18),
              label: const Text('开始排练'),
              onPressed: _start,
            ),
          ),
        ],
      ),
    );
  }
}
