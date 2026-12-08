import 'dart:async';
import 'dart:io';

import 'package:record/record.dart';

/// 录音会话：深模块，拥有一次录音的全部状态。
/// Interface：start/pause/resume/stop + elapsed()/path；时长公式唯一，三处消费不漂移。
/// [Clock] 注入生产=DateTime.now，测试=假钟 → 「≥10s 入库」业务规则可测。
typedef Clock = DateTime Function();

/// stop 失败时的文件策略（两处合法调用点的差异显式进接口）：
/// - discard：跟读——文件可能不完整，删掉防泄漏/防误导回放
/// - keep：即兴——时长已计、录音是资产，宁入库后补跑
enum StopFailPolicy { discard, keep }

class RecordingSession {
  final AudioRecorder _recorder = AudioRecorder();
  final Clock _now;
  String _path;

  RecordingSession({required Clock clock, required String path})
      : _now = clock,
        _path = path;

  String get path => _path;

  /// 乐观 UI 用：录音器启动前先占位路径，文档目录解析完成后改正式路径。
  void retargetPath(String newPath) => _path = newPath;
  bool _active = false;
  bool _paused = false;
  DateTime? _segStart; // 当前未入账片段的起点
  Duration _accumulated = Duration.zero;

  // 振幅采样（v0.12 流畅度测量的原料）：采集收在本 module 内，
  // record 插件的订阅细节不过 seam；start(collectAmplitude:) 显式开启
  //（widget 测试关——Timer.periodic 会挂死 pumpAndSettle）。
  StreamSubscription<Amplitude>? _ampSub;
  final List<double?> _ampSamples = [];

  bool get isActive => _active;
  bool get isPaused => _paused;

  /// 唯一时长公式：已入账 + 未入账片段。
  Duration elapsed() => _accumulated + _currentSeg();

  Duration _currentSeg() =>
      (_active && !_paused && _segStart != null)
          ? _now().difference(_segStart!)
          : Duration.zero;

  /// 开始录音。false = 权限被拒（调用方提示）；异常向上抛（调用方 catch 提示）。
  Future<bool> start({bool collectAmplitude = false}) async {
    if (!await _recorder.hasPermission()) return false;
    await _recorder.start(
        const RecordConfig(
            encoder: AudioEncoder.aacLc,
            sampleRate: 44100,
            numChannels: 1,
            bitRate: 64000),
        path: _path);
    _active = true;
    _paused = false;
    _segStart = _now();
    _accumulated = Duration.zero;
    if (collectAmplitude) {
      _ampSub = _recorder
          .onAmplitudeChanged(const Duration(milliseconds: 100))
          .listen((a) => _ampSamples.add(a.current));
    }
    return true;
  }

  /// 取走振幅样本（取后清空）并停采样。 fluencyFromAmplitude 的原料。
  List<double?> drainAmplitudeSamples() {
    _ampSub?.cancel();
    _ampSub = null;
    final out = List<double?>.of(_ampSamples);
    _ampSamples.clear();
    return out;
  }

  Future<void> pause() async {
    if (!_active || _paused) return;
    _accumulated += _now().difference(_segStart!);
    _segStart = null;
    await _recorder.pause();
    _paused = true;
  }

  Future<void> resume() async {
    if (!_active || !_paused) return;
    await _recorder.resume();
    _segStart = _now();
    _paused = false;
  }

  /// 结束并落盘。ok=false 表示 recorder.stop 失败。
  Future<(Duration, bool)> stop({StopFailPolicy onFail = StopFailPolicy.discard}) async {
    if (!_active) return (Duration.zero, false);
    if (!_paused && _segStart != null) {
      _accumulated += _now().difference(_segStart!);
    }
    _segStart = null;
    _active = false;
    await _ampSub?.cancel();
    _ampSub = null;
    try {
      await _recorder.stop();
      return (_accumulated, true);
    } catch (_) {
      if (onFail == StopFailPolicy.discard) {
        final f = File(_path);
        if (await f.exists()) {
          try {
            await f.delete();
          } catch (_) {}
        }
      }
      return (_accumulated, false);
    }
  }

  /// 丢弃会话并删除半成品文件（PopScope 离开路径）。
  Future<void> discard() async {
    await _ampSub?.cancel();
    _ampSub = null;
    if (_active) {
      try {
        await _recorder.stop();
      } catch (_) {}
    }
    _active = false;
    final f = File(_path);
    if (await f.exists()) {
      try {
        await f.delete();
      } catch (_) {}
    }
  }

  Future<void> dispose() async {
    await _ampSub?.cancel();
    await _recorder.dispose();
  }
}

/// 录音文件名：素材标题 + 时间戳（如 滕王阁序_20261117_153012.m4a）。
/// 公开纯函数，测试直接 import 不再重复实现。
String recordingFileName(String title, DateTime at) {
  final safe = title.replaceAll(RegExp(r'[\\/:*?"<>|\s]'), '_');
  final t = safe.length > 30 ? safe.substring(0, 30) : safe;
  String two(int n) => n.toString().padLeft(2, '0');
  return '${t}_${at.year}${two(at.month)}${two(at.day)}'
      '_${two(at.hour)}${two(at.minute)}${two(at.second)}.m4a';
}
