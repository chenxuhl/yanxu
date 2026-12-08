import 'package:flutter/material.dart';

import '../widgets/app_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/db.dart';
import '../data/materials.dart';
import '../data/paths.dart';
import '../data/providers.dart';
import '../widgets/app_colors.dart';
import '../data/recording_list.dart';
import '../widgets/app_typography.dart';
import 'history_page.dart' show recordingRow;

/// 全部录音（跨素材总列表）。支持多选批量操作：
/// 长按进入多选 → 点选/全选 → 批量删除 / 批量导出。
class RecordingsPage extends ConsumerStatefulWidget {
  const RecordingsPage({super.key});

  @override
  ConsumerState<RecordingsPage> createState() => _RecordingsPageState();
}

class _RecordingsPageState extends ConsumerState<RecordingsPage> {
  bool _selectMode = false;
  final Set<int> _selected = {};

  void _exitSelect() => setState(() {
    _selectMode = false;
    _selected.clear();
  });

  Future<void> _batchDelete(AppDb db, List<Recording> rows) async {
    final list = rows.where((r) => _selected.contains(r.id)).toList();
    if (list.isEmpty) return;
    // 确认弹窗
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('删除 ${list.length} 条录音'),
        content: const Text('录音文件将一并删除，不可恢复。确定吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: context.palette.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final (done, fail) = await ref
        .read(recordingListProvider.notifier)
        .deleteAll(db, list);
    if (!mounted) return;
    _exitSelect();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(fail > 0 ? '已删除 $done 条，$fail 条失败' : '已删除 $done 条录音'),
      ),
    );
  }

  Future<void> _batchShare(List<Recording> rows) async {
    final list = rows.where((r) => _selected.contains(r.id)).toList();
    if (list.isEmpty) return;
    try {
      final (done, fail) = await ref
          .read(recordingListProvider.notifier)
          .shareAll(list);
      if (!mounted) return;
      _exitSelect();
      if (fail > 0) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$fail 个文件不存在，已跳过')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('导出失败：$e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final db = ref.watch(dbProvider);
    final playingId = ref.watch(recordingListProvider);
    final rows = ref.watch(allRecordingsProvider).valueOrNull ?? [];
    final titles = ref.watch(materialsProvider).valueOrNull;
    final allSelected = _selected.isNotEmpty && _selected.length == rows.length;

    return Scaffold(
      appBar: AppBar(
        title: Text(_selectMode ? '已选 ${_selected.length} 项' : '全部录音'),
        leading: _selectMode
            ? IconButton(icon: AppIcon(AppIcons.close), onPressed: _exitSelect)
            : null,
        actions: [
          if (_selectMode) ...[
            // 全选/取消全选
            IconButton(
              icon: AppIcon(allSelected ? AppIcons.square : AppIcons.checkSquare),
              tooltip: allSelected ? '取消全选' : '全选',
              onPressed: () => setState(() {
                if (allSelected) {
                  _selected.clear();
                } else {
                  _selected.addAll(rows.map((r) => r.id));
                }
              }),
            ),
          ],
        ],
      ),
      body: rows.isEmpty
          ? const Center(child: Text('还没有录音'))
          : ListView.builder(
              itemCount: rows.length,
              itemBuilder: (_, i) {
                final r = rows[i];
                final playing = r.id == playingId;
                final title = titles == null
                    ? r.materialId
                    : materialById(titles, r.materialId).title;
                final row = recordingRow(
                  context,
                  ref,
                  db,
                  r,
                  playing,
                  key: ValueKey(r.id),
                  title: title,
                );

                if (!_selectMode) {
                  // 普通模式：点行跳该素材历史页定位单条；长按进入多选
                  return GestureDetector(
                    onTap: () => context.push('/history/${r.materialId}'),
                    onLongPress: () => setState(() {
                      _selectMode = true;
                      _selected.add(r.id);
                    }),
                    child: row,
                  );
                }
                // 多选模式：点击切换勾选
                return Card(
                  margin: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                  child: CheckboxListTile(
                    value: _selected.contains(r.id),
                    onChanged: (_) => setState(() {
                      _selected.contains(r.id)
                          ? _selected.remove(r.id)
                          : _selected.add(r.id);
                    }),
                    secondary: AppIcon(
                      playing ? AppIcons.waveform : AppIcons.playCircle,
                      color: playing ? context.palette.danger : null,
                    ),
                    title: Text(title, style: AppTypography.listTitle),
                    subtitle: Text(
                      '${fmtDateTime(r.createdAt)} · ${r.durationSec} 秒',
                      style: AppTypography.meta,
                    ),
                    controlAffinity: ListTileControlAffinity.leading,
                  ),
                );
              },
            ),
      // 批量操作栏（多选模式时出现）
      bottomNavigationBar: _selectMode
          ? SafeArea(
              child: BottomAppBar(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    TextButton.icon(
                      onPressed: _selected.isEmpty
                          ? null
                          : () => _batchShare(rows),
                      icon: AppIcon(AppIcons.share),
                      label: const Text('导出'),
                    ),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: context.palette.danger,
                      ),
                      onPressed: _selected.isEmpty
                          ? null
                          : () => _batchDelete(db, rows),
                      icon: AppIcon(AppIcons.trash),
                      label: const Text('删除'),
                    ),
                  ],
                ),
              ),
            )
          : null,
    );
  }
}
