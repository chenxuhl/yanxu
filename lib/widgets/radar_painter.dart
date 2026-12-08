import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_typography.dart';

/// 六角雷达（GLOSSARY「能力画像」Q14/Q18/Q23）：固定六角，角序由传入 map 决定。
/// 缺测量的角收在近圆心（r*0.06）并在轴标签下加「暂未测量」——留空不估分。
class RadarChart extends StatelessWidget {
  final Map<String, double?> values; // 0-10，null=暂未测量
  final double size;
  const RadarChart({super.key, required this.values, this.size = 260});

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _RadarPainter(values, context.palette),
        size: Size.square(size),
      );
}

class _RadarPainter extends CustomPainter {
  final Map<String, double?> values;
  final AppPalette palette;
  _RadarPainter(this.values, this.palette);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 46; // 留轴标签空间
    final dims = values.keys.toList();
    final n = dims.length;

    final grid = Paint()
      ..style = PaintingStyle.stroke
      ..color = palette.cardBorder
      ..strokeWidth = 1;

    // 网格环（六边形，4 环）
    for (var ring = 1; ring <= 4; ring++) {
      final path = Path();
      for (var i = 0; i <= n; i++) {
        final at = _vertex(center, radius * ring / 4, i, n);
        if (i == 0) {
          path.moveTo(at.dx, at.dy);
        } else {
          path.lineTo(at.dx, at.dy);
        }
      }
      canvas.drawPath(path, grid);
    }
    // 轴线
    for (var i = 0; i < n; i++) {
      canvas.drawLine(center, _vertex(center, radius, i, n), grid);
    }

    // 数据多边形：缺失角收在近圆心（视觉留空而非估分）
    final data = Path();
    for (var i = 0; i <= n; i++) {
      final v = values[dims[i % n]];
      final r = v == null ? radius * 0.06 : radius * (v.clamp(0, 10) / 10);
      final at = _vertex(center, r, i, n);
      if (i == 0) {
        data.moveTo(at.dx, at.dy);
      } else {
        data.lineTo(at.dx, at.dy);
      }
    }
    canvas.drawPath(
        data,
        Paint()
          ..color = palette.primary.withValues(alpha: 0.18)
          ..style = PaintingStyle.fill);
    canvas.drawPath(
        data,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = palette.primary
          ..strokeWidth = 2);

    // 轴标签 + 缺测标注
    for (var i = 0; i < n; i++) {
      final dim = dims[i];
      final v = values[dim];
      final at = _vertex(center, radius + 26, i, n);
      final tp = TextPainter(
        text: TextSpan(
            text: dim,
            // 12px（audit P2 #8：11px 中档屏可读性临界），ink + w600 已有
            style: AppTypography.caption.copyWith(
                color: palette.ink,
                fontWeight: FontWeight.w600,
                fontSize: 12)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, at - Offset(tp.width / 2, tp.height / 2));
      if (v == null) {
        final sub = TextPainter(
          text: TextSpan(
              text: '暂未测量',
              style:
                  AppTypography.caption.copyWith(color: palette.hint, fontSize: 9)),
          textDirection: TextDirection.ltr,
        )..layout();
        sub.paint(canvas, at - Offset(sub.width / 2, tp.height / 2 + sub.height + 2));
      }
    }
  }

  Offset _vertex(Offset c, double r, int i, int n) {
    // 起始角 -90°（顶角），顺时针
    final angle = -math.pi / 2 + 2 * math.pi * i / n;
    return c + Offset(r * math.cos(angle), r * math.sin(angle));
  }

  @override
  bool shouldRepaint(covariant _RadarPainter old) =>
      old.values != values || old.palette != palette;
}
