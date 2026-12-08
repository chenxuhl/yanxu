import 'package:flutter/material.dart';

import '../widgets/app_icons.dart';

import '../widgets/app_typography.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/db.dart';
import '../data/paths.dart';
import '../data/providers.dart';
import '../widgets/app_colors.dart';
import '../data/recording_list.dart';

/// 单素材录音历史。播放/分享/删除全部委托共享控制器，列表数据来自
/// familyHistoryProvider——控制器删除后自动刷新。
class HistoryPage extends ConsumerWidget {
  final String materialId;
  const HistoryPage({super.key, required this.materialId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(dbProvider);
    final playingId = ref.watch(recordingListProvider);
    final rows = ref.watch(familyHistoryProvider(materialId)).valueOrNull ?? [];
    return Scaffold(
      appBar: AppBar(title: const Text('录音历史')),
      body: rows.isEmpty
          ? const Center(child: Text('暂无录音'))
          : ListView.builder(
              itemCount: rows.length,
              itemBuilder: (_, i) => recordingRow(
                context,
                ref,
                db,
                rows[i],
                rows[i].id == playingId,
                title: fmtDateTime(rows[i].createdAt),
              ),
            ),
    );
  }
}

/// 两个列表页共用的行 UI 与操作（播放/分享/删除走控制器，错误统一提示）。
/// [title] 默认为录音时间；全部录音页传素材名。
/// [onTap] 点行回调（全部录音页传「跳该素材历史页」定位单条，IDEAS ①轮搭车）。
Widget recordingRow(
  BuildContext context,
  WidgetRef ref,
  AppDb db,
  Recording r,
  bool playing, {
  String? title,
  Key? key,
  VoidCallback? onTap,
}) {
  final controller = ref.read(recordingListProvider.notifier);
  Future<void> guarded(Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e'.replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  // 与挑战录音库同一种皮：Card 行（此前裸 ListTile 坐 desk 上，两种表面语言）
  return Card(
    margin: const EdgeInsets.fromLTRB(12, 6, 12, 0),
    child: ListTile(
      key: key,
      onTap: onTap,
      leading: AppIcon(
        playing ? AppIcons.waveform : AppIcons.playCircle,
        color: playing ? context.palette.danger : null,
      ),
      title: Text(
        title ?? fmtDateTime(r.createdAt),
        style: AppTypography.listTitle,
      ),
      subtitle: Text(
        '${fmtDateTime(r.createdAt)} · ${r.durationSec} 秒${playing ? ' · 播放中' : ''}',
        style: AppTypography.meta,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: AppIcon(playing ? AppIcons.stop : AppIcons.play),
            onPressed: () =>
                guarded(() => controller.togglePlay(r.id, r.filePath)),
          ),
          IconButton(
            icon: AppIcon(AppIcons.share),
            tooltip: '导出/分享',
            onPressed: () => guarded(() => controller.share(r.filePath)),
          ),
          IconButton(
            icon: AppIcon(AppIcons.trash),
            onPressed: () => guarded(() => controller.delete(db, r)),
          ),
        ],
      ),
    ),
  );
}
