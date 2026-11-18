import 'package:flutter/material.dart';

/// 统一错误 SnackBar：剥 Exception 前缀，格式一处定义（此前 5 处各抄一遍）。
void showErr(BuildContext context, Object e) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('$e'.replaceFirst('Exception: ', ''))));
}
