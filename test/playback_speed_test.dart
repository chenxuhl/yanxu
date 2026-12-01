import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:yanxu/data/recording_list.dart';

/// D 回放倍速：循环顺序与显示值（纯 Notifier，无平台依赖）。
void main() {
  test('倍速循环 1.0 → 1.5 → 2.0 → 1.0', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final notifier = container.read(playbackSpeedProvider.notifier);
    expect(container.read(playbackSpeedProvider), 1.0);
    expect(notifier.cycle(), 1.5);
    expect(container.read(playbackSpeedProvider), 1.5);
    expect(notifier.cycle(), 2.0);
    expect(container.read(playbackSpeedProvider), 2.0);
    expect(notifier.cycle(), 1.0);
    expect(container.read(playbackSpeedProvider), 1.0);
  });
}
