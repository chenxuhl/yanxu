// ponytail: material.dart 弃用是 info 级；material_ui 在 3.50 stable 尚不可用，保持旧入口
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'pages/home_page.dart';
import 'pages/topics_page.dart';
import 'router.dart';

void main() {
  runApp(const ProviderScope(child: YanxuApp()));
}

/// 言序暖纸墨主题 + 双 tab 骨架：跟读（首页）/ 即兴挑战（话题库）。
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
        TargetPlatform.android: CupertinoPageTransitionsBuilder(),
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

/// 底部导航壳：跟读 / 即兴挑战 两个主 tab（('/')路由挂载，深链/二级页仍走 go_router）。
class ShellTabs extends StatefulWidget {
  const ShellTabs({super.key});

  @override
  State<ShellTabs> createState() => _ShellTabsState();
}

class _ShellTabsState extends State<ShellTabs> {
  int _index = 0;

  static const _tabs = <Widget>[
    HomePage(),
    TopicsPage(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _index, children: _tabs),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book),
            label: '跟读',
          ),
          NavigationDestination(
            icon: Icon(Icons.forum_outlined),
            selectedIcon: Icon(Icons.forum),
            label: '即兴挑战',
          ),
        ],
      ),
    );
  }
}
