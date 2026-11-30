import 'package:flutter/material.dart';

/// reduced-motion 尊重：系统开「减弱动效」时返回零时长（动画直跳终态）。
/// 用法：duration: motionOf(context, base: 240ms)
Duration motionOf(BuildContext context, {int base = 240}) =>
    MediaQuery.of(context).disableAnimations ? Duration.zero : Duration(milliseconds: base);
