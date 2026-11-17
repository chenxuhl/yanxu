import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:yanxu/pages/home_page.dart';

/// 回归测试：首页瀑布流必须渲染出素材卡。
/// 背景：v0.2.4 卡片 Row(stretch) 在无界高度下 crash，整页白屏（所有文章消失）。
void main() {
  testWidgets('首页渲染素材卡片不崩溃', (tester) async {
    // 预置假 asset（首页从 materials.json 加载）
    const json = '''
{"version":1,"materials":[
 {"id":"t1","title":"测试篇","author":"张三","body":"第一句。第二句。",
  "annotated":"第一句。第二句。","sentences":["第一句。"],"category":"童话故事"}
]}''';
    final binding = TestWidgetsFlutterBinding.ensureInitialized();
    // 覆盖 asset 读取
    binding.defaultBinaryMessenger.setMockMessageHandler(
        'flutter/assets', (ByteData? message) async {
      final bytes = Uint8List.fromList(utf8.encode(json));
      return ByteData.view(bytes.buffer);
    });

    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: HomePage())),
    );
    await tester.pumpAndSettle();

    // 素材卡必须出现（此前 stretch bug 导致整页渲染失败）
    // 单篇素材同时出现在「今日推荐」和瀑布流，故断言 findsWidgets
    expect(find.text('测试篇'), findsWidgets);
  });
}
