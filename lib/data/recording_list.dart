import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:share_plus/share_plus.dart';

import 'db.dart';
import 'paths.dart';
import 'providers.dart';

/// 录音列表控制器：全 app 唯一 AudioPlayer + playingId。
/// 两个列表页（单素材历史 / 全部录音）共用，跨页双播自然消除。
class RecordingListController extends AutoDisposeNotifier<int?> {
  late final AudioPlayer _player = AudioPlayer();

  @override
  int? build() {
    // 播放自然结束复位
    _player.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed) {
        this.state = null;
      }
    });
    ref.onDispose(_player.dispose);
    return null;
  }

  int? get playingId => state;

  Future<void> togglePlay(int id, String storedPath) async {
    if (state == id) {
      await _player.stop();
      state = null;
      return;
    }
    state = id;
    try {
      final path = await resolveRecordingPath(storedPath);
      if (!await File(path).exists()) {
        throw Exception('文件不存在');
      }
      await _player.setFilePath(path);
      await _player.play();
    } catch (e) {
      state = null;
      throw Exception('播放失败：$e');
    }
  }

  Future<void> share(String storedPath) async {
    final path = await resolveRecordingPath(storedPath);
    if (!await File(path).exists()) {
      throw Exception('文件不存在');
    }
    await Share.shareXFiles([XFile(path)],
        subject: '言序跟读录音', text: '言序跟读录音');
  }

  /// 删除：停播 → 删文件 → 删库 → 集中 invalidate（原 4 处散落配对收敛于此）。
  Future<void> delete(AppDb db, Recording r) async {
    if (state == r.id) {
      await _player.stop();
      state = null;
    }
    final f = File(await resolveRecordingPath(r.filePath));
    if (await f.exists()) await f.delete();
    await db.deleteRecording(r.id);
    ref.invalidate(homeStatsProvider);
    ref.invalidate(recordingCountsProvider);
  }
}

final recordingListProvider =
    AutoDisposeNotifierProvider<RecordingListController, int?>(
        RecordingListController.new);
