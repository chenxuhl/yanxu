// ponytail: material.dart 弃用是 info 级；material_ui 在 3.50 stable 尚不可用，保持旧入口
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../widgets/app_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'pages/home_page.dart';
import 'pages/profile_page.dart';
import 'pages/topics_page.dart';
import 'router.dart';
import 'widgets/app_colors.dart';

void main() {
  runApp(const ProviderScope(child: YanxuApp()));
}

/// 言序 · 纸墨设计系统（v2）
/// 三层纸色 + 墨绿主色 + 衬线标题字 + 极简控件皮肤。
/// 颜色一律走 AppColors 令牌（页面禁止字面色）。
class YanxuApp extends StatelessWidget {
  const YanxuApp({super.key});

  @override
  Widget build(BuildContext context) {
    const seed = AppColors.primary;
    const paper = AppColors.paper;
    final scheme = ColorScheme.fromSeed(seedColor: seed).copyWith(
      surface: paper,
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: paper,
    );

    final textTheme = ThemeData(brightness: Brightness.light).textTheme;
    const serifFamily = 'serif'; // 系统衬线栈：安卓映射思源宋/丝黑宋，iOS 映射宋体
    final theme = ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      textTheme: textTheme
          .apply(bodyColor: AppColors.ink, displayColor: AppColors.ink)
          .copyWith(
            // 标题级全衬线化——「言之有序」的书卷气从 typography 开始
            displayLarge: textTheme.displayLarge?.copyWith(
              fontFamily: serifFamily,
            ),
            displayMedium: textTheme.displayMedium?.copyWith(
              fontFamily: serifFamily,
            ),
            displaySmall: textTheme.displaySmall?.copyWith(
              fontFamily: serifFamily,
            ),
            headlineLarge: textTheme.headlineLarge?.copyWith(
              fontFamily: serifFamily,
            ),
            headlineMedium: textTheme.headlineMedium?.copyWith(
              fontFamily: serifFamily,
            ),
            headlineSmall: textTheme.headlineSmall?.copyWith(
              fontFamily: serifFamily,
            ),
            titleLarge: textTheme.titleLarge?.copyWith(fontFamily: serifFamily),
            titleMedium: textTheme.titleMedium?.copyWith(
              fontFamily: serifFamily,
            ),
          ),
      scaffoldBackgroundColor: AppColors.desk, // 桌面底衬
      appBarTheme: const AppBarTheme(
        centerTitle: false,
        toolbarHeight: 48, // 密度优先：顶栏从默认 56 压到 48
        titleTextStyle: TextStyle(
          fontFamily: serifFamily,
          fontSize: 17,
          fontWeight: FontWeight.w600,
          color: AppColors.inkDeep,
        ),
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        foregroundColor: AppColors.inkDeep,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: paper,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
          side: BorderSide(color: AppColors.cardBorder, width: 1),
        ),
      ),
      // 输入框全局皮肤（audit P1-2）：白底细线 + 墨绿聚焦，一处收敛
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.cardBorder, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.2),
        ),
      ),
      // 卡内 ListTile：呼吸感全局节奏——水平 16、垂直 6（此前 12/2 太挤）
      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: paper,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      chipTheme: const ChipThemeData(side: BorderSide.none),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: seed,
          foregroundColor: Colors.white,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(12)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: seed),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: paper,
        indicatorColor: seed.withValues(alpha: 0.12),
        surfaceTintColor: Colors.transparent,
        height: 60, // 密度优先：底栏 68→60，还给中间内容
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: selected ? seed : AppColors.navIdle,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            color: selected ? seed : AppColors.navIdle,
          );
        }),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.inkDeep,
        contentTextStyle: TextStyle(color: Colors.white, fontSize: 14),
      ),
      dividerTheme: const DividerThemeData(color: AppColors.cardBorder),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
    );

    return MaterialApp.router(title: '言序', theme: theme, routerConfig: router);
  }
}

/// 底部导航壳：跟读 / 即兴挑战 两个主 tab（('/')路由挂载，深链/二级页仍走 go_router）。
/// 纸墨导航：位于内容之上，四周留边，悬浮纸卡形态。
class ShellTabs extends StatefulWidget {
  const ShellTabs({super.key});

  @override
  State<ShellTabs> createState() => _ShellTabsState();
}

class _ShellTabsState extends State<ShellTabs> {
  int _index = 0;
  final PageController _page = PageController();

  static const _tabs = <Widget>[
    _KeepAliveTab(HomePage()),
    _KeepAliveTab(TopicsPage()),
    _KeepAliveTab(ProfilePage()),
  ];

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // 左右滑动切换 tab（用户定案）；子页保活，滑走不丢滚动位置
      body: PageView(
        controller: _page,
        onPageChanged: (i) => setState(() => _index = i),
        children: _tabs,
      ),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
        child: ClipRRect(
          // 底导航与卡同一半径 16（audit P2 #7：22 介于卡 16/对话框 20 之间多一档）
          borderRadius: BorderRadius.circular(16),
          child: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: (i) => _page.jumpToPage(i),
            destinations: [
              NavigationDestination(
                icon: AppIcon(AppIcons.bookOpen),
                selectedIcon: AppIcon(AppIcons.bookOpen),
                label: '跟读',
              ),
              NavigationDestination(
                icon: AppIcon(AppIcons.forum),
                selectedIcon: AppIcon(AppIcons.forum),
                label: '即兴挑战',
              ),
              NavigationDestination(
                icon: AppIcon(AppIcons.hexagon),
                selectedIcon: AppIcon(AppIcons.hexagon),
                label: '画像',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// PageView 子页保活：滑走不丢滚动位置与 Riverpod 流状态。
class _KeepAliveTab extends StatefulWidget {
  const _KeepAliveTab(this.child);

  final Widget child;

  @override
  State<_KeepAliveTab> createState() => _KeepAliveTabState();
}

class _KeepAliveTabState extends State<_KeepAliveTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
