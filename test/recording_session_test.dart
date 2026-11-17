import 'package:flutter_test/flutter_test.dart';

import 'package:yanxu/data/recording_session.dart'
    show recordingFileName;

void main() {
  group('recordingFileName', () {
    test('标题+时间戳格式', () {
      final n = recordingFileName('滕王阁序', DateTime(2026, 11, 17, 15, 30, 12));
      expect(n, '滕王阁序_20261117_153012.m4a');
    });

    test('非法字符安全化', () {
      final n = recordingFileName('a/b\\c*d?e f', DateTime(2026, 1, 2, 3, 4, 5));
      expect(n, 'a_b_c_d_e_f_20260102_030405.m4a');
    });

    test('超长标题截断到 30 字', () {
      final long = 'x' * 50;
      final n = recordingFileName(long, DateTime(2026, 1, 1));
      expect(n.startsWith('x' * 30), isTrue);
      expect(n.length, 30 + '_20260101_000000.m4a'.length);
    });
  });
}
