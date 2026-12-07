import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:share_plus/share_plus.dart';

import 'db.dart';
import 'paths.dart';
import 'providers.dart';

/// 回放倍速（听自己录音复盘用）：1.0 → 1.5 → 2.0 循环。全局一个播放器，全局一个倍速。
final playbackSpeedProvider =
    NotifierProvider<PlaybackSpeedNotifier, double>(PlaybackSpeedNotifier.new);

class PlaybackSpeedNotifier extends Notifier<double> {
  @override
  double build() => 1.0;

  double cycle() {
    state = state == 1.0 ? 1.5 : (state == 1.5 ? 2.0 : 1.0);
    return state;
  }
}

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

  /// 倍速循环 + 应用到播放器（控制点唯一入口，UI 不协调两个 provider）。
  Future<double> cycleSpeed() async {
    final s = ref.read(playbackSpeedProvider.notifier).cycle();
    await _player?.setSpeed(s);
    return s;
  }

  Future<void> togglePlay(int id, String storedPath,
      {bool applySpeed = false}) async {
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
      // 倍速继承只在有倍速 UI 的页面启用（话题历史页），
      // 其余页面恒 1.0——否则别处静默继承 2.0x 且无处调回
      if (applySpeed) {
        await player.setSpeed(ref.read(playbackSpeedProvider));
      }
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
    ref.invalidate(practiceProgressProvider);
    ref.invalidate(recordingCountsProvider);
    // 列表刷新：两个列表页 watch 这两个 provider，删除后自动重建
    ref.invalidate(allRecordingsProvider);
    ref.invalidate(familyHistoryProvider(r.materialId));
  }

  /// 批量删除：返回（成功数, 失败数）。逐条容错，一条失败不阻塞其余。
  Future<(int, int)> deleteAll(AppDb db, List<Recording> list) async {
    if (state != null) {
      // 正在播放的行若在删除范围，先停
      final playing = list.where((r) => r.id == state).toList();
      if (playing.isNotEmpty) {
        state = null;
        await _player?.stop();
      }
    }
    var ok = 0, fail = 0;
    for (final r in list) {
      try {
        if (state == r.id) {
          state = null;
          await _player?.stop();
        }
        final f = File(await resolveRecordingPath(r.filePath));
        if (await f.exists()) {
          try {
            await f.delete();
          } catch (_) {}
        }
        await db.deleteRecording(r.id);
        ok++;
      } catch (_) {
        fail++;
      }
    }
    if (ok > 0) {
      ref.invalidate(practiceProgressProvider);
      ref.invalidate(recordingCountsProvider);
      ref.invalidate(allRecordingsProvider);
      // family 逐素材失效
      for (final id in list.map((r) => r.materialId).toSet()) {
        ref.invalidate(familyHistoryProvider(id));
      }
    }
    return (ok, fail);
  }

  /// 批量导出：一次分享面板带出全部文件。返回（成功数, 失败数）。
  Future<(int, int)> shareAll(List<Recording> list) async {
    final files = <XFile>[];
    var fail = 0;
    for (final r in list) {
      try {
        final path = await resolveRecordingPath(r.filePath);
        if (await File(path).exists()) {
          files.add(XFile(path));
        } else {
          fail++;
        }
      } catch (_) {
        fail++;
      }
    }
    if (files.isNotEmpty) {
      await Share.shareXFiles(files, subject: '言序跟读录音（${files.length} 个）');
    }
    return (files.length, fail);
  }

  /// 批量删除即兴尝试（挑战录音库用）：文件 + 库行，逐条容错。
  Future<(int, int)> deleteAttempts(AppDb db, List<SpeechAttempt> list) async {
    if (state != null && list.any((a) => a.id == state)) {
      state = null;
      await _player?.stop();
    }
    var ok = 0, fail = 0;
    for (final a in list) {
      try {
        final f = File(await resolveRecordingPath(a.filePath));
        if (await f.exists()) {
          try {
            await f.delete();
          } catch (_) {}
        }
        await db.deleteAttempt(a.id);
        ok++;
      } catch (_) {
        fail++;
      }
    }
    if (ok > 0) {
      ref.invalidate(practiceProgressProvider);
      ref.invalidate(allAttemptsProvider);
      ref.invalidate(attemptCountsProvider);
      for (final id in list.map((a) => a.topicId).toSet()) {
        ref.invalidate(attemptsProvider(id));
      }
    }
    return (ok, fail);
  }

  /// 批量导出即兴尝试。
  Future<(int, int)> shareAttempts(List<SpeechAttempt> list) async {
    final files = <XFile>[];
    var fail = 0;
    for (final a in list) {
      try {
        final path = await resolveRecordingPath(a.filePath);
        if (await File(path).exists()) {
          files.add(XFile(path));
        } else {
          fail++;
        }
      } catch (_) {
        fail++;
      }
    }
    if (files.isNotEmpty) {
      await Share.shareXFiles(files, subject: '言序挑战录音（${files.length} 个）');
    }
    return (files.length, fail);
  }
}

final recordingListProvider =
    AutoDisposeNotifierProvider<RecordingListController, int?>(
        RecordingListController.new);
