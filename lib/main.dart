// ponytail: material.dart 弃用是 info 级；material_ui 在 3.50 stable 尚不可用，保持旧入口
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../widgets/app_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/providers.dart';
import 'pages/home_page.dart';
import 'pages/profile_page.dart';
import 'pages/topics_page.dart';
import 'router.dart';
import 'widgets/app_colors.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 主题偏好预载：避免「用户选了浅色/深色，首帧闪系统色」
  final saved =
      (await SharedPreferences.getInstance()).getString(kThemeModePref);
  runApp(ProviderScope(
    overrides: [
      if (saved != null)
        themeModeProvider.overrideWith((ref) => themeModeOf(saved)),
    ],
    child: const YanxuApp(),
  ));
}

/// 言序 · 纸墨设计系统（v2）
/// 三层纸色 + 墨绿主色 + 衬线标题字 + 极简控件皮肤。
/// 颜色一律 `context.palette` 令牌（页面禁止字面色/直引静态实例）；
/// 亮暗双套由 AppPalette.light/dark 承载，跟随系统切换（深色模式轮）。
class YanxuApp extends ConsumerWidget {
  const YanxuApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: '言序',
      theme: yanxuTheme(Brightness.light),
      darkTheme: yanxuTheme(Brightness.dark),
      themeMode: ref.watch(themeModeProvider),
      routerConfig: router,
    );
  }
}

ThemeData yanxuTheme(Brightness brightness) {
  final palette = brightness == Brightness.dark
      ? AppPalette.dark
      : AppPalette.light;
  final seed = palette.primary;
  final paper = palette.paper;
  final scheme = brightness == Brightness.dark
      ? ColorScheme.fromSeed(
            seedColor: seed,
            brightness: Brightness.dark,
          ).copyWith(
            surface: paper,
            surfaceContainerLowest: paper,
            surfaceContainerLow: paper,
          )
      : ColorScheme.fromSeed(seedColor: seed).copyWith(
          surface: paper,
          surfaceContainerLowest: Colors.white,
          surfaceContainerLow: paper,
        );

  final textTheme = ThemeData(brightness: brightness).textTheme;
  const serifFamily = 'serif'; // 系统衬线栈：安卓映射思源宋/丝黑宋，iOS 映射宋体
  final theme = ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    extensions: [palette],
    textTheme: textTheme
          .apply(bodyColor: palette.ink, displayColor: palette.ink)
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
      scaffoldBackgroundColor: palette.desk, // 桌面底衬
      appBarTheme: AppBarTheme(
        centerTitle: false,
        toolbarHeight: 48, // 密度优先：顶栏从默认 56 压到 48
        titleTextStyle: TextStyle(
          fontFamily: serifFamily,
          fontSize: 17,
          fontWeight: FontWeight.w600,
          color: palette.inkDeep,
        ),
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        foregroundColor: palette.inkDeep,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: paper,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(16)),
          side: BorderSide(color: palette.cardBorder, width: 1),
        ),
      ),
      // 输入框全局皮肤（audit P1-2）：纸底细线 + 主色聚焦，一处收敛
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: paper,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: palette.cardBorder, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: palette.primary, width: 1.2),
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
            color: selected ? seed : palette.navIdle,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            color: selected ? seed : palette.navIdle,
          );
        }),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: palette.ink,
        contentTextStyle: TextStyle(color: palette.paper, fontSize: 14),
      ),
      dividerTheme: DividerThemeData(color: palette.cardBorder),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
    );
    return theme;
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
