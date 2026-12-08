import 'package:flutter/material.dart';

/// 自绘线性图标族（restyle 轮：Material Icons 全量退役，单一图标体系）。
/// 语法：24 网格 / 2px 圆头笔画 / 无填充（旋钮、点用 fill）。
/// 颜色/尺寸走 IconTheme（NavigationBar 会注入选中态色），可显式覆盖。
class AppIcon extends StatelessWidget {
  final IconDef def;
  final double? size;
  final Color? color;

  const AppIcon(this.def, {super.key, this.size, this.color});

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final s = size ?? theme.size ?? 24.0;
    final c = color ?? theme.color ?? const Color(0xFF2E3328);
    // 注意：不要在此包 Center/UnconstrainedBox——InputDecorator.prefixIcon 等
    // min 约束位会连带布局异常；尺寸钳制交给调用方的 prefixIconConstraints。
    return SizedBox.square(
      dimension: s,
      child: CustomPaint(painter: _IconPainter(def, c)),
    );
  }
}

/// 一枚图标的几何定义。
class IconDef {
  final List<Path> strokes;
  final List<Path> fills;
  const IconDef(this.strokes, [this.fills = const []]);
}

class _IconPainter extends CustomPainter {
  final IconDef def;
  final Color color;
  _IconPainter(this.def, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 24;
    // 笔画固定 24 网格单位：canvas.scale 统一缩放，任意尺寸同光学重量（勿乘 scale，双重缩放会随尺寸变粗细）
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    canvas.scale(scale);
    for (final p in def.strokes) {
      canvas.drawPath(p, stroke);
    }
    for (final p in def.fills) {
      canvas.drawPath(p, fill);
    }
  }

  @override
  bool shouldRepaint(_IconPainter old) =>
      old.color != color || !identical(old.def, def);
}

Path _line(double x1, double y1, double x2, double y2) => Path()
  ..moveTo(x1, y1)
  ..lineTo(x2, y2);

Path _poly(List<double> pts, {bool close = false}) {
  final p = Path()..moveTo(pts[0], pts[1]);
  for (var i = 2; i < pts.length; i += 2) {
    p.lineTo(pts[i], pts[i + 1]);
  }
  if (close) p.close();
  return p;
}

Path _circle(double cx, double cy, double r) =>
    Path()..addOval(Rect.fromCircle(center: Offset(cx, cy), radius: r));

Path _dots(List<Offset> cs, double r) {
  final p = Path();
  for (final c in cs) {
    p.addOval(Rect.fromCircle(center: c, radius: r));
  }
  return p;
}

Path _rrect(double l, double t, double w, double h, double r) => Path()
  ..addRRect(
    RRect.fromRectAndRadius(Rect.fromLTWH(l, t, w, h), Radius.circular(r)),
  );

/// 圆弧（角度制，0°=右，顺时针为正）。
Path _arc(double cx, double cy, double r, double startDeg, double sweepDeg) {
  final rect = Rect.fromCircle(center: Offset(cx, cy), radius: r);
  return Path()..arcTo(
    rect,
    startDeg * 3.14159265 / 180,
    sweepDeg * 3.14159265 / 180,
    true,
  );
}

/// —— 图标注册表（几何即定义，改形改这里）——
class AppIcons {
  AppIcons._();

  /// 跟读：摊开的书（两页 + 书脊）
  static final IconDef bookOpen = IconDef([
    Path()
      ..moveTo(12, 6)
      ..cubicTo(10, 4.6, 7, 4.5, 4.5, 5.2)
      ..lineTo(4.5, 17.3)
      ..cubicTo(7, 16.6, 10, 16.8, 12, 18.2)
      ..cubicTo(14, 16.8, 17, 16.6, 19.5, 17.3)
      ..lineTo(19.5, 5.2)
      ..cubicTo(17, 4.5, 14, 4.6, 12, 6),
    _line(12, 6, 12, 18.2),
  ]);

  /// 即兴挑战：两段对话气泡（带尾巴）
  static final IconDef forum = IconDef([
    _rrect(3.5, 4.5, 10, 6.5, 2.5),
    _poly([5.5, 11, 5.5, 13.5, 8.2, 11]),
    _rrect(10.5, 13, 10, 6.5, 2.5),
    _poly([18.5, 13, 18.5, 10.5, 15.8, 13]),
  ]);

  /// 画像：六角雷达（外壳网格 + 内嵌数据多边形，与画像页雷达同构）
  static final IconDef hexagon = IconDef([
    _poly([
      12,
      4.5,
      18.6,
      8.25,
      18.6,
      15.75,
      12,
      19.5,
      5.4,
      15.75,
      5.4,
      8.25,
    ], close: true),
    // 内嵌数据形：偏右上的一小块「长出来的六边形」（雷达数据的意象）
    _poly([
      12,
      8.6,
      16.2,
      10.9,
      14.9,
      15.1,
      10.6,
      14.6,
      8.6,
      10.7,
    ], close: true),
  ]);

  /// 录音麦克风
  static final IconDef mic = IconDef([
    _rrect(9.5, 3.5, 5, 9.5, 2.5),
    _arc(12, 11.5, 6, 0, 180),
    _line(12, 17.5, 12, 20),
    _line(9, 20, 15, 20),
  ]);

  /// 播放圈
  static final IconDef playCircle = IconDef([
    _circle(12, 12, 7.8),
    _poly([10.4, 9.2, 15, 12, 10.4, 14.8], close: true),
  ]);

  /// 播放三角
  static final IconDef play = IconDef([
    _poly([8.5, 5.5, 17.5, 12, 8.5, 18.5], close: true),
  ]);

  /// 暂停双杠
  static final IconDef pause = IconDef([
    _line(9, 5.5, 9, 18.5),
    _line(15, 5.5, 15, 18.5),
  ]);

  /// 停止方
  static final IconDef stop = IconDef([_rrect(7, 7, 10, 10, 2)]);

  /// 声波（播放中指示）
  static final IconDef waveform = IconDef([
    _line(4.5, 10.5, 4.5, 13.5),
    _line(8.25, 7.5, 8.25, 16.5),
    _line(12, 4.5, 12, 19.5),
    _line(15.75, 7.5, 15.75, 16.5),
    _line(19.5, 10.5, 19.5, 13.5),
  ]);

  /// 右箭头
  static final IconDef chevronRight = IconDef([
    _poly([9.5, 6, 15.5, 12, 9.5, 18]),
  ]);

  /// 返回箭头
  static final IconDef arrowLeft = IconDef([
    _line(19, 12, 5.5, 12),
    _poly([11, 5.5, 4.5, 12, 11, 18.5]),
  ]);

  /// 设置：三滑杆 + 旋钮
  static final IconDef sliders = IconDef(
    [_line(4, 7, 20, 7), _line(4, 12, 20, 12), _line(4, 17, 20, 17)],
    [
      _dots([
        const Offset(9, 7),
        const Offset(15, 12),
        const Offset(8, 17),
      ], 2.2),
    ],
  );

  /// 搜索
  static final IconDef search = IconDef([
    _circle(10.8, 10.8, 5.2),
    _line(14.9, 14.9, 19.2, 19.2),
  ]);

  /// 上行趋势
  static final IconDef trendingUp = IconDef([
    _poly([4, 16, 10, 10, 13.5, 13.5, 20, 7]),
    _poly([16.5, 7, 20, 7, 20, 10.5]),
  ]);

  /// 下行趋势
  static final IconDef trendingDown = IconDef([
    _poly([4, 8, 10, 14, 13.5, 10.5, 20, 17]),
    _poly([16.5, 17, 20, 17, 20, 13.5]),
  ]);

  /// 靶心（本次重点/练前画像）
  static final IconDef target = IconDef(
    [
      _circle(12, 12, 6.5),
      _line(12, 3.5, 12, 6),
      _line(12, 18, 12, 20.5),
      _line(3.5, 12, 6, 12),
      _line(18, 12, 20.5, 12),
    ],
    [_circle(12, 12, 1.6)],
  );

  /// 勾选圈
  static final IconDef checkCircle = IconDef([
    _circle(12, 12, 7.8),
    _poly([8.7, 12.1, 10.9, 14.3, 15.2, 9.8]),
  ]);

  /// 历史（弧 + 逆时针箭头 + 指针）
  static final IconDef history = IconDef([
    _arc(12, 12, 7.5, -90, 300),
    _poly([5.5, 8.25, 4.2, 6.9]),
    _poly([5.5, 8.25, 7.3, 7.5]),
    _poly([12, 9, 12, 12.5, 14.5, 14]),
  ]);

  /// AI 星芒
  static final IconDef sparkle = IconDef(
    [
      _poly([
        12,
        4,
        13.6,
        10.4,
        20,
        12,
        13.6,
        13.6,
        12,
        20,
        10.4,
        13.6,
        4,
        12,
        10.4,
        10.4,
      ], close: true),
    ],
    [_circle(18.8, 5.2, 1.3)],
  );

  /// 灯泡
  static final IconDef lightbulb = IconDef([
    Path()
      ..moveTo(7.5, 9.5)
      ..arcTo(
        Rect.fromCircle(center: const Offset(12, 9.5), radius: 4.5),
        3.14159,
        -3.14159,
        true,
      )
      ..cubicTo(16.2, 11.3, 15.2, 12.6, 14.6, 13.4)
      ..cubicTo(14.3, 13.9, 14.2, 14.4, 14.2, 15)
      ..lineTo(9.8, 15)
      ..cubicTo(9.8, 14.4, 9.7, 13.9, 9.4, 13.4)
      ..cubicTo(8.8, 12.6, 7.8, 11.3, 7.5, 9.5),
    _line(10, 17.5, 14, 17.5),
    _line(10.5, 20, 13.5, 20),
  ]);

  /// 读速表
  static final IconDef gauge = IconDef(
    [_arc(12, 15.5, 7.5, -180, 180), _line(12, 13.5, 15.5, 8.8)],
    [_circle(12, 13.5, 1.6)],
  );

  /// 字号 A +
  static final IconDef textIncrease = IconDef([
    _poly([5, 17, 9, 7, 13, 17]),
    _line(6.8, 13.5, 11.2, 13.5),
    _line(18, 8.5, 18, 15.5),
    _line(14.5, 12, 21.5, 12),
  ]);

  /// 字号 A −
  static final IconDef textDecrease = IconDef([
    _poly([5, 17, 9, 7, 13, 17]),
    _line(6.8, 13.5, 11.2, 13.5),
    _line(14.5, 12, 21.5, 12),
  ]);

  /// 学士帽（面试模拟）
  static final IconDef school = IconDef([
    _poly([12, 5, 21, 9, 12, 13, 3, 9], close: true),
    Path()
      ..moveTo(7, 11.2)
      ..lineTo(7, 15.3)
      ..cubicTo(7, 16.7, 9.2, 17.7, 12, 17.7)
      ..cubicTo(14.8, 17.7, 17, 16.7, 17, 15.3)
      ..lineTo(17, 11.2),
  ]);

  /// 文档笔（素材/范文）
  static final IconDef doc = IconDef([
    _rrect(5, 3.5, 12, 17, 2),
    _line(8.5, 8, 12, 8),
    _line(8.5, 11.5, 12, 11.5),
    Path()
      ..moveTo(14.5, 17)
      ..cubicTo(17, 13.5, 18.8, 9.5, 19.5, 5.5)
      ..cubicTo(16, 6.2, 13.5, 8.5, 12.8, 12)
      ..lineTo(14.5, 17),
  ]);

  /// 评审气泡
  static final IconDef review = IconDef([
    _rrect(3.5, 5, 17, 11, 2),
    _line(7, 9, 14, 9),
    _line(7, 12, 11, 12),
  ]);

  /// 柱状图（画像统计）
  static final IconDef bars = IconDef([
    _rrect(4, 4, 16, 16, 2),
    _line(8.5, 15.5, 8.5, 11),
    _line(12, 15.5, 12, 8.5),
    _line(15.5, 15.5, 15.5, 13),
  ]);

  /// 问号气泡（面试题）
  static final IconDef quiz = IconDef([
    _rrect(3.5, 4, 17, 15, 2.5),
    Path()
      ..moveTo(10.2, 9.2)
      ..cubicTo(10.2, 7.9, 11.1, 7, 12.2, 7)
      ..cubicTo(13.4, 7, 14.3, 7.9, 14.3, 9)
      ..cubicTo(14.3, 10.4, 12.4, 10.7, 12, 12)
      ..cubicTo(11.9, 12.4, 12, 12.7, 12, 13.2),
    _line(12, 15.6, 12, 15.7),
  ]);

  /// 云上传
  static final IconDef cloudUpload = IconDef([
    Path()
      ..moveTo(6.5, 17.5)
      ..cubicTo(4.6, 17.5, 3.5, 16, 3.5, 14.4)
      ..cubicTo(3.5, 12.7, 4.8, 11.4, 6.3, 11.3)
      ..cubicTo(6.7, 8.4, 9.1, 6.3, 12, 6.3)
      ..cubicTo(15, 6.3, 17.4, 8.6, 17.6, 11.5)
      ..cubicTo(19.3, 11.7, 20.5, 13.1, 20.5, 14.7)
      ..cubicTo(20.5, 16.3, 19.2, 17.5, 17.6, 17.5)
      ..lineTo(15, 17.5),
    _poly([9.7, 12.3, 12, 10, 14.3, 12.3]),
    _line(12, 10.5, 12, 16),
  ]);

  /// 关闭
  static final IconDef close = IconDef([
    _line(6, 6, 18, 18),
    _line(18, 6, 6, 18),
  ]);

  /// 删除
  static final IconDef trash = IconDef([
    _line(4.5, 6.5, 19.5, 6.5),
    Path()
      ..moveTo(9, 6.5)
      ..lineTo(9, 5)
      ..cubicTo(9, 4.4, 9.5, 4, 10, 4)
      ..lineTo(14, 4)
      ..cubicTo(14.5, 4, 15, 4.4, 15, 5)
      ..lineTo(15, 6.5),
    Path()
      ..moveTo(6.5, 6.5)
      ..lineTo(7.3, 18.5)
      ..cubicTo(7.35, 19.3, 8, 20, 8.8, 20)
      ..lineTo(15.2, 20)
      ..cubicTo(16, 20, 16.65, 19.3, 16.7, 18.5)
      ..lineTo(17.5, 6.5),
    _line(10, 10.5, 10, 16.5),
    _line(14, 10.5, 14, 16.5),
  ]);

  /// 勾选框（全选）
  static final IconDef checkSquare = IconDef([
    _rrect(4, 4, 16, 16, 3),
    _poly([8.5, 12, 11, 14.5, 16, 9.5]),
  ]);

  /// 空框（取消全选）
  static final IconDef square = IconDef([_rrect(4, 4, 16, 16, 3)]);

  /// 双箭头循环（换一题）
  static final IconDef cycle = IconDef([
    _arc(12, 12, 7.5, -160, 130),
    _poly([17.9, 5.2, 17.9, 9.2, 13.9, 9.2]),
    _arc(12, 12, 7.5, 20, 130),
    _poly([6.1, 18.8, 6.1, 14.8, 10.1, 14.8]),
  ]);

  /// 分享导出
  static final IconDef share = IconDef([
    Path()
      ..moveTo(9, 8.5)
      ..lineTo(7.5, 8.5)
      ..cubicTo(6.4, 8.5, 5.5, 9.4, 5.5, 10.5)
      ..lineTo(5.5, 18)
      ..cubicTo(5.5, 19.1, 6.4, 20, 7.5, 20)
      ..lineTo(16.5, 20)
      ..cubicTo(17.6, 20, 18.5, 19.1, 18.5, 18)
      ..lineTo(18.5, 10.5)
      ..cubicTo(18.5, 9.4, 17.6, 8.5, 16.5, 8.5)
      ..lineTo(15, 8.5),
    _poly([8.8, 6.2, 12, 3, 15.2, 6.2]),
    _line(12, 3.5, 12, 13),
  ]);

  /// 乐库（音符）
  static final IconDef note = IconDef([
    _poly([9.2, 17.5, 9.2, 6.5, 19, 4.5, 19, 15.5]),
    _circle(7, 17.5, 2.2),
    _circle(16.8, 15.5, 2.2),
  ]);

  /// 错误圈
  static final IconDef errorOutline = IconDef([
    _circle(12, 12, 7.8),
    _line(12, 7.8, 12, 12.8),
    _line(12, 15.8, 12, 15.9),
  ]);

  /// 逆时针回放
  static final IconDef replay = IconDef([
    _arc(12, 12, 7.5, 90, -300),
    _poly([12, 19.5, 12, 15.8]),
    _poly([12, 19.5, 14.8, 16.7]),
  ]);
}
