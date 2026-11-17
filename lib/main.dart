// ponytail: material.dart 弃用是 info 级；material_ui 在 3.50 stable 尚不可用，保持旧入口
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'router.dart';

void main() {
  runApp(const ProviderScope(child: YanxuApp()));
}

/// 言序暖纸墨主题：贴合「言之有序」的文气。
/// 主色松绿墨、背景暖纸白、圆角/投影基线全 app 统一。
class YanxuApp extends StatelessWidget {
  const YanxuApp({super.key});

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF3D6B5C);
    final scheme = ColorScheme.fromSeed(seedColor: seed);
    final base = ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      scaffoldBackgroundColor: const Color(0xFFFAF8F4), // 暖纸白
      appBarTheme: const AppBarTheme(
        centerTitle: true,
        backgroundColor: Color(0xFFFAF8F4),
        scrolledUnderElevation: 0,
      ),
      cardTheme: const CardThemeData(
        elevation: 0,
        color: Colors.white,
        surfaceTintColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: CupertinoPageTransitionsBuilder(), // 右滑返回 + 共享轴感
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      }),
    );
    return MaterialApp.router(
      title: '言序',
      theme: base,
      routerConfig: router,
    );
  }
}
