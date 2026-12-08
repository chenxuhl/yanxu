import 'package:flutter/material.dart';

/// 全 app 颜色令牌唯一来源。页面禁止字面色（Hallmark Floor 1），
/// 也禁止直引 AppPalette 静态实例——一律 `context.palette.x`（随主题切换）。
/// 语义分组：纸墨基底 / 墨绿主色 / 分类色 / 反馈色。
/// 深色 = 深墨绿纸（2026-12-08 深色模式轮）：同语义换亮度，不换语义。
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  final Color paper; // 卡片纸面
  final Color desk; // 桌面底衬
  final Color cardBorder;
  final Color ink; // 正文墨色
  final Color inkDeep; // AppBar 前景/深墨
  final Color primary; // 松绿墨
  final Color primarySoft; // 12% 透明选中底
  final Color hint; // 辅助文字（对纸 ≥4.5:1）
  final Color navIdle; // 底栏未选中
  final Color danger; // 反馈填充/图标用
  final Color good;
  final Color warn;
  final Color fire; // 打卡火印
  final Color warnText; // 反馈色文本变体（小字 4.5:1，audit F1）
  final Color goodText;
  final Color dangerText;
  final Color challenge; // 即兴挑战入口（黛蓝）
  final Map<String, Color> categoryColors;

  const AppPalette({
    required this.paper,
    required this.desk,
    required this.cardBorder,
    required this.ink,
    required this.inkDeep,
    required this.primary,
    required this.primarySoft,
    required this.hint,
    required this.navIdle,
    required this.danger,
    required this.good,
    required this.warn,
    required this.fire,
    required this.warnText,
    required this.goodText,
    required this.dangerText,
    required this.challenge,
    required this.categoryColors,
  });

  /// 亮 = 原纸墨（历史值原样保留）
  static const light = AppPalette(
    paper: Color(0xFFF7F4EE),
    desk: Color(0xFFEFEAE0),
    cardBorder: Color(0xFFE3DDCE),
    ink: Color(0xFF2E3328),
    inkDeep: Color(0xFF304A3F),
    primary: Color(0xFF3D6B5C),
    primarySoft: Color(0x143D6B5C),
    hint: Color(0xFF6F6A5E),
    navIdle: Color(0xFF8A857A),
    danger: Colors.red,
    good: Color(0xFF3D8B5F),
    warn: Color(0xFFD9912F),
    fire: Color(0xFFE8590C),
    warnText: Color(0xFF8A5A10),
    goodText: Color(0xFF2A6B3F),
    dangerText: Color(0xFFB3261E),
    challenge: Color(0xFF4E6E81),
    categoryColors: {
      '古文经典': Color(0xFF8D6E4C),
      '童话故事': Color(0xFFF2994A),
      '诗词歌赋': Color(0xFF2F8F83),
      '散文随笔': Color(0xFF6B8E4E),
      '口播训练': Color(0xFF4E6E81),
      '时事观点': Color(0xFF4E6E81),
      '人生哲思': Color(0xFF6B8E4E),
      '职场成长': Color(0xFF8D6E4C),
      '面试模拟': Color(0xFFF2994A),
    },
  );

  /// 暗 = 深墨绿纸：基底压暗、主色/文字提亮，对比锚点不变
  static const dark = AppPalette(
    paper: Color(0xFF1F2421),
    desk: Color(0xFF171B19),
    cardBorder: Color(0xFF363E39),
    ink: Color(0xFFE9E5DB),
    inkDeep: Color(0xFFCFE0D6),
    primary: Color(0xFF6FA090),
    primarySoft: Color(0x146FA090),
    hint: Color(0xFF9AA29B),
    navIdle: Color(0xFF757D76),
    danger: Color(0xFFE5625A),
    good: Color(0xFF58A873),
    warn: Color(0xFFE0A54B),
    fire: Color(0xFFF07038),
    warnText: Color(0xFFE3B662),
    goodText: Color(0xFF82CB9B),
    dangerText: Color(0xFFFF8D85),
    challenge: Color(0xFF8FB3C6),
    categoryColors: {
      '古文经典': Color(0xFFC9A87E),
      '童话故事': Color(0xFFF0B368),
      '诗词歌赋': Color(0xFF45B5A8),
      '散文随笔': Color(0xFFA3CB72),
      '口播训练': Color(0xFF8FB3C6),
      '时事观点': Color(0xFF8FB3C6),
      '人生哲思': Color(0xFFA3CB72),
      '职场成长': Color(0xFFC9A87E),
      '面试模拟': Color(0xFFF0B368),
    },
  );

  Color categoryOf(String? category) =>
      category == null ? primary : (categoryColors[category] ?? primary);

  /// 分数三档色（唯一实现：ReviewCard / 录音库 tile 共用）。
  /// 返回文本安全变体（分数是文字不是图标，audit F1）。
  Color scoreOf(double score) {
    if (score >= 8) return goodText;
    if (score >= 5) return warnText;
    return dangerText;
  }

  AppPalette copyWith({
    Color? paper,
    Color? desk,
    Color? cardBorder,
    Color? ink,
    Color? inkDeep,
    Color? primary,
    Color? primarySoft,
    Color? hint,
    Color? navIdle,
    Color? danger,
    Color? good,
    Color? warn,
    Color? fire,
    Color? warnText,
    Color? goodText,
    Color? dangerText,
    Color? challenge,
    Map<String, Color>? categoryColors,
  }) =>
      AppPalette(
        paper: paper ?? this.paper,
        desk: desk ?? this.desk,
        cardBorder: cardBorder ?? this.cardBorder,
        ink: ink ?? this.ink,
        inkDeep: inkDeep ?? this.inkDeep,
        primary: primary ?? this.primary,
        primarySoft: primarySoft ?? this.primarySoft,
        hint: hint ?? this.hint,
        navIdle: navIdle ?? this.navIdle,
        danger: danger ?? this.danger,
        good: good ?? this.good,
        warn: warn ?? this.warn,
        fire: fire ?? this.fire,
        warnText: warnText ?? this.warnText,
        goodText: goodText ?? this.goodText,
        dangerText: dangerText ?? this.dangerText,
        challenge: challenge ?? this.challenge,
        categoryColors: categoryColors ?? this.categoryColors,
      );

  @override
  AppPalette lerp(covariant AppPalette? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    final keys = <String>{...categoryColors.keys, ...other.categoryColors.keys};
    return AppPalette(
      paper: l(paper, other.paper),
      desk: l(desk, other.desk),
      cardBorder: l(cardBorder, other.cardBorder),
      ink: l(ink, other.ink),
      inkDeep: l(inkDeep, other.inkDeep),
      primary: l(primary, other.primary),
      primarySoft: Color.lerp(primarySoft, other.primarySoft, t)!,
      hint: l(hint, other.hint),
      navIdle: l(navIdle, other.navIdle),
      danger: l(danger, other.danger),
      good: l(good, other.good),
      warn: l(warn, other.warn),
      fire: l(fire, other.fire),
      warnText: l(warnText, other.warnText),
      goodText: l(goodText, other.goodText),
      dangerText: l(dangerText, other.dangerText),
      challenge: l(challenge, other.challenge),
      categoryColors: {
        for (final k in keys)
          k: l(categoryColors[k] ?? primary, other.categoryColors[k] ?? other.primary),
      },
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AppPalette &&
      other.paper == paper &&
      other.desk == desk &&
      other.cardBorder == cardBorder &&
      other.ink == ink &&
      other.inkDeep == inkDeep &&
      other.primary == primary &&
      other.primarySoft == primarySoft &&
      other.hint == hint &&
      other.navIdle == navIdle &&
      other.danger == danger &&
      other.good == good &&
      other.warn == warn &&
      other.fire == fire &&
      other.warnText == warnText &&
      other.goodText == goodText &&
      other.dangerText == dangerText &&
      other.challenge == challenge &&
      other.categoryColors.toString() == categoryColors.toString();

  @override
  int get hashCode => Object.hash(
      paper, desk, cardBorder, ink, inkDeep, primary, primarySoft, hint,
      navIdle, danger, good, warn, fire, warnText, goodText, dangerText,
      challenge, categoryColors.toString());
}

/// 令牌取用唯一入口：`context.palette.x`。主题未挂 extension 时回落亮色
/// （widget 测试用裸 MaterialApp 不挂主题，零改动）。
extension AppPaletteOnContext on BuildContext {
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ?? AppPalette.light;
}
