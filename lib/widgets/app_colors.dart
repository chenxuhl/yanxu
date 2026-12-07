import 'package:flutter/material.dart';

/// 全 app 颜色令牌唯一来源。页面禁止字面色（Hallmark Floor 1）。
/// 语义分组：纸墨基底 / 墨绿主色 / 分类色 / 反馈色。
abstract final class AppColors {
  // 纸墨基底
  static const paper = Color(0xFFF7F4EE); // 卡片纸面
  static const desk = Color(0xFFEFEAE0); // 桌面底衬
  static const cardBorder = Color(0xFFE3DDCE);
  static const ink = Color(0xFF2E3328); // 正文墨色
  static const inkDeep = Color(0xFF304A3F); // AppBar 前景/深墨

  // 主色（松绿墨）
  static const primary = Color(0xFF3D6B5C);
  static const primarySoft = Color(0x143D6B5C); // 12% 透明选中底

  // 辅助文字：纸面对比 4.6:1（旧 #9A9689 仅 2.6:1 不达标）
  static const hint = Color(0xFF6F6A5E);

  // 底栏未选中
  static const navIdle = Color(0xFF8A857A);

  // 反馈（填充/图标用，对纸 ≥3:1）
  static const danger = Colors.red;
  static const good = Color(0xFF3D8B5F);
  static const warn = Color(0xFFD9912F);
  static const fire = Color(0xFFE8590C); // 打卡火印（替代 Colors.orange/deepOrange 双写）

  // 反馈色文本变体（audit F1：小字需 4.5:1，填充色仅 2.4-3.8）——
  // 彩色文字一律用这组；图标、填充、tint 底仍用上面三个
  static const warnText = Color(0xFF8A5A10); // 纸面 5.4:1
  static const goodText = Color(0xFF2A6B3F); // 纸面 5.8:1
  static const dangerText = Color(0xFFB3261E); // 纸面 6.0:1

  // 即兴挑战入口色（原 4A69BD 靛蓝，换黛蓝：低饱和纸上不刺，与墨绿主色同调）
  static const challenge = Color(0xFF4E6E81);

  // 分类色（首页瀑布流色条/chip/即兴入口）
  static const categoryColors = <String, Color>{
    '古文经典': Color(0xFF8D6E4C),
    '童话故事': Color(0xFFF2994A),
    '诗词歌赋': Color(0xFF2F8F83),
    '散文随笔': Color(0xFF6B8E4E),
    '口播训练': Color(0xFF4E6E81),
    // 话题四类
    '时事观点': Color(0xFF4E6E81),
    '人生哲思': Color(0xFF6B8E4E),
    '职场成长': Color(0xFF8D6E4C),
    '面试模拟': Color(0xFFF2994A),
  };

  static Color categoryOf(String? category) =>
      category == null ? primary : (categoryColors[category] ?? primary);

  /// 分数三档色（唯一实现：ReviewCard / 录音库 tile 共用）。
  /// 返回文本安全变体（分数是文字不是图标，audit F1）。
  static Color scoreOf(BuildContext context, double score) {
    if (score >= 8) return goodText;
    if (score >= 5) return warnText;
    return Theme.of(context).colorScheme.error;
  }
}
