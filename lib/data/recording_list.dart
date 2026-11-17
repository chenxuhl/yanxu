import 'dart:async';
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
  // 惰性创建：纯 Dart 测试环境里 AudioPlayer 构造要 platform channel，
  // delete 等非播放路径在测试中不触碰播放器即可测。
  AudioPlayer? _player;
  StreamSubscription? _sub;
  int _playToken = 0; // 竞态防护：只有最新一次播放请求允许操作播放器
  bool _alive = true; // auto-dispose 后 stream 回调不再触 state

  AudioPlayer _ensurePlayer() {
    if (_player == null) {
      final player = _player = AudioPlayer();
      _sub = player.playerStateStream.listen((state) {
        if (state.processingState == ProcessingState.completed) {
          if (_alive) {
            this.state = null;
          }
        }
      });
    }
    return _player!;
  }

  @override
  int? build() {
    _alive = true;
    _playToken++;
    ref.onDispose(() {
      _alive = false;
      _sub?.cancel();
      _player?.dispose();
    });
    return null;
  }

  int? get playingId => state;

  Future<void> togglePlay(int id, String storedPath) async {
    if (state == id) {
      state = null;
      await _player?.stop();
      return;
    }
    final token = ++_playToken;
    state = id;
    try {
      final path = await resolveRecordingPath(storedPath);
      if (!await File(path).exists()) {
        throw Exception('文件不存在');
      }
      // 过期请求直接丢弃（用户已点了别的行）
      if (token != _playToken) return;
      final player = _ensurePlayer();
      await player.stop(); // 掐掉上一首，防 setFilePath/play 交错
      await player.setFilePath(path);
      await player.play();
    } catch (e) {
      if (token == _playToken && _alive) {
        state = null;
        throw Exception('播放失败：$e');
      }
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

  /// 删除：停播 → 删文件 → 删库 → invalidate 全部相关列表与统计。
  Future<void> delete(AppDb db, Recording r) async {
    if (state == r.id) {
      state = null;
      await _player?.stop();
    }
    final f = File(await resolveRecordingPath(r.filePath));
    if (await f.exists()) {
      try {
        await f.delete();
      } catch (_) {} // 文件删不掉不阻塞删库记录
    }
    await db.deleteRecording(r.id);
    ref.invalidate(homeStatsProvider);
    ref.invalidate(recordingCountsProvider);
    // 列表刷新：两个列表页 watch 这两个 provider，删除后自动重建
    ref.invalidate(allRecordingsProvider);
    ref.invalidate(familyHistoryProvider(r.materialId));
  }
}

final recordingListProvider =
    AutoDisposeNotifierProvider<RecordingListController, int?>(
        RecordingListController.new);
