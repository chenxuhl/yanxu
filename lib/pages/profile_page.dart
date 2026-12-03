import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/providers.dart';
import '../services/ability_profile.dart';
import '../services/review_result.dart';
import '../widgets/app_colors.dart';
import '../widgets/app_typography.dart';
import '../widgets/radar_painter.dart';

/// 能力画像页（GLOSSARY Q12/Q14）：六角雷达 + 打分四角明细 + 短板。
/// 客观两角（吐字/流畅）待 v0.12/v0.13 本地测量落地后点亮。
class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(abilityProfileProvider);
    final weaknesses = ref.watch(weaknessProfileProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('能力画像')),
      body: profile.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('画像加载失败: $e')),
        data: (p) {
          if (!p.hasData) {
            return Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                // 空态即预告：虚线六角 + 六个角的名称——「将来长这样」
                CustomPaint(
                  painter: _EmptyRadarPainter(),
                  size: const Size(230, 230),
                ),
                const SizedBox(height: 20),
                Text('先完成一次即兴挑战，\n六边形会随练习慢慢长出来',
                    textAlign: TextAlign.center,
                    style: AppTypography.body
                        .copyWith(color: AppColors.hint, height: 1.8)),
              ]),
            );
          }
          final values = {for (final d in kRadarDims) d: p.dims[d]!.avg};
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 20, 8, 8),
                  child: RadarChart(values: values),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
                child: Text('表达流畅由录音自动测量；吐字清晰为近似值（跟读转写比对）',
                    style: AppTypography.caption.copyWith(color: AppColors.hint)),
              ),
              const SizedBox(height: 8),
              // 六角全渲染：客观两角（吐字/流畅）已测量的也显示分数行
              for (final d in kRadarDims) _dimRow(p.dims[d]!),
              weaknesses.when(
                loading: () => const SizedBox.shrink(),
                error: (_, __) => const SizedBox.shrink(),
                data: (w) =>
                    (w == null || w.isEmpty) ? const SizedBox.shrink() : _weakCard(w),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _dimRow(DimProfile d) {
    final avg = d.avg;
    return Card(
      margin: const EdgeInsets.only(top: 8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(children: [
          SizedBox(
              width: 64,
              child: Text(d.dim, style: AppTypography.listTitle)),
          const SizedBox(width: 8),
          Expanded(
            child: Stack(children: [
              Container(
                height: 6,
                decoration: BoxDecoration(
                  color: AppColors.cardBorder,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              FractionallySizedBox(
                widthFactor: avg == null ? 0 : (avg / 10).clamp(0, 1),
                child: Container(
                  height: 6,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ]),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 84,
            child: Text(
              avg == null
                  ? '暂无评分'
                  : '${avg.toStringAsFixed(1)} 分 · ${d.samples} 次',
              textAlign: TextAlign.right,
              style: AppTypography.caption.copyWith(color: AppColors.hint),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _weakCard(List<String> w) {
    return Card(
      margin: const EdgeInsets.only(top: 8),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.track_changes, size: 14, color: AppColors.primary),
            const SizedBox(width: 6),
            Text('你的短板（AI 从历次建议中归纳）',
                style: AppTypography.caption
                    .copyWith(fontWeight: FontWeight.w600, color: AppColors.primary)),
          ]),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final item in w)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(item, style: AppTypography.body),
                ),
            ],
          ),
        ]),
      ),
    );
  }
}

/// 空态雷达占位：虚线六角 + 六个角的灰字名称——「这就是将来的形状」。
class _EmptyRadarPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2 + 2);
    final radius = size.width / 2 - 44;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..color = AppColors.cardBorder
      ..strokeWidth = 1.5;

    Offset v(int i) {
      final a = -math.pi / 2 + 2 * math.pi * i / 6;
      return center + Offset(radius * math.cos(a), radius * math.sin(a));
    }

    // 虚线边：每 10px 画 5px 段
    for (var i = 0; i < 6; i++) {
      final a = v(i), b = v((i + 1) % 6);
      final len = (b - a).distance;
      final seg = 10;
      for (var d = 0.0; d < len; d += seg) {
        final e = d + 5 > len ? len : d + 5;
        canvas.drawLine(
            a + (b - a) * (d / len), a + (b - a) * (e / len), paint);
      }
    }
    // 角标签
    for (var i = 0; i < kRadarDims.length; i++) {
      final at =
          v(i) + Offset.fromDirection((v(i) - center).direction, 16);
      final tp = TextPainter(
        text: TextSpan(
            text: kRadarDims[i],
            style: AppTypography.caption.copyWith(color: AppColors.hint)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, at - Offset(tp.width / 2, tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(covariant _EmptyRadarPainter old) => false;
}
