// ponytail: material.dart 弃用是 info 级；material_ui 在 3.50 stable 尚不可用，保持旧入口
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'router.dart';

void main() {
  runApp(const ProviderScope(child: YanxuApp()));
}

class YanxuApp extends StatelessWidget {
  const YanxuApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: '言序',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2E6E5B)),
        useMaterial3: true,
      ),
      routerConfig: router,
    );
  }
}
