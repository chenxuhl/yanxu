import 'package:flutter/material.dart';

/// 纸墨字号刻度（唯一来源，审计病因 1 的解法）。
/// 页面禁止裸 TextStyle(fontSize:…)：一律引用本刻度或 theme 的 textRoles。
/// 5 档：11 标注 / 13 正文 / 15 列表标题 / 17 衬线标题 / 22 衬线展示 + 56 计时器。
class AppTypography {
  AppTypography._();

  /// 标注/辅助（图例、时间戳、统计标签）。
  static const caption =
      TextStyle(fontSize: 11, height: 1.35);

  /// 正文/说明。
  static const body = TextStyle(fontSize: 13, height: 1.5);

  /// 列表标题/行主文本。
  static const listTitle =
      TextStyle(fontSize: 15, fontWeight: FontWeight.w600);

  /// 卡片/区块标题（衬线，书卷气落点）。
  static const serifTitle = TextStyle(
      fontSize: 17,
      fontWeight: FontWeight.w700,
      fontFamily: 'serif');

  /// 数字展示（统计大数、倒计时，衬线）。
  static const serifDisplay = TextStyle(
      fontSize: 22,
      fontWeight: FontWeight.w700,
      fontFamily: 'serif');

  /// 会话页倒计时专用。
  static const timer = TextStyle(
      fontSize: 56,
      fontWeight: FontWeight.w700,
      fontFamily: 'serif');
}
