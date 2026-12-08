import 'package:flutter/material.dart';

import '../widgets/app_icons.dart';

import 'app_colors.dart';
import 'app_typography.dart';

/// 圆形控制钮：录音/结束/暂停等录音控制统一件（radius 36 + 下方 12px 标签）。
/// 此前 reader_page._circleBtn 与 topic_session_page._circle 各抄一份。
class CircleButton extends StatelessWidget {
  final IconDef icon;
  final String label;
  final Color background;
  final Color foreground;
  final VoidCallback onPressed;

  const CircleButton({
    super.key,
    required this.icon,
    required this.label,
    required this.background,
    required this.foreground,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircleAvatar(
          radius: 36,
          backgroundColor: background,
          child: IconButton(
            icon: AppIcon(icon, size: 34),
            color: foreground,
            onPressed: onPressed,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: AppTypography.meta.copyWith(
            color: background == context.palette.danger
                ? context.palette.dangerText
                : Theme.of(context).hintColor,
          ),
        ),
      ],
    );
  }
}

/// 录音中离开的确认弹窗壳（文案两页一致）；返回 true = 用户选择丢弃。
/// discard 动作由调用方执行（策略各页不同）。
Future<bool> confirmDiscardRecording(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('正在录音'),
      content: const Text('离开页面将丢弃本次录音，确定吗？'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('继续录音'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: TextButton.styleFrom(
            foregroundColor: context.palette.danger,
            textStyle: const TextStyle(fontWeight: FontWeight.w600),
          ),
          child: const Text('丢弃并离开'),
        ),
      ],
    ),
  );
  return ok == true;
}
