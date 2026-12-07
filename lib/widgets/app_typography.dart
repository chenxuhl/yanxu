import 'package:flutter/material.dart';

/// 纸墨字号刻度（唯一来源，审计病因 1 的解法）。
/// 页面禁止裸 TextStyle(fontSize:…)：一律引用本刻度（tools/check_typography.py 会拦）。
/// 字重纪律（2026-12-07 排版轮定案）：w400 正文 / w600 标题与强调；
/// w700 仅 timer 56px 展示级——系统 serif 回退无真 Bold，小字号 w700 是伪粗。
/// 衬线只用于 ≥17px 的标题与数字，密集卡片区（瀑布流/列表）用无衬线。
/// 7 档：11 caption / 12 meta / 13 body / 15 listTitle /
/// 17 serifTitle / 20 serifLead / 22 serifDisplay + 56 timer。
class AppTypography {
  AppTypography._();

  /// 标注/辅助（图例、时间戳、统计标签、徽章）。
  static const caption = TextStyle(fontSize: 11, height: 1.35);

  /// 次要信息（卡片元信息行、列表 subtitle、按钮下的说明）。
  static const meta = TextStyle(fontSize: 12, height: 1.35);

  /// 正文/说明。
  static const body = TextStyle(fontSize: 13, height: 1.5);

  /// 列表标题/行主文本（无衬线，密集卡片区）。
  static const listTitle = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    height: 1.3,
  );

  /// 卡片/区块标题（衬线，书卷气落点）。
  static const serifTitle = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w600,
    fontFamily: 'serif',
  );

  /// 区块主标题（处方卡/会话题面，衬线）。
  static const serifLead = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w600,
    fontFamily: 'serif',
  );

  /// 数字展示（统计大数、倒计时，衬线）。
  static const serifDisplay = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w600,
    fontFamily: 'serif',
  );

  /// 会话页倒计时专用（全 app 唯一 w700）。
  static const timer = TextStyle(
    fontSize: 56,
    fontWeight: FontWeight.w700,
    fontFamily: 'serif',
  );
}
