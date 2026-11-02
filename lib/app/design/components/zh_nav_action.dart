import 'package:flutter/material.dart';

/// 导航栏操作，与平台控件实现无关。
class ZhNavAction {
  const ZhNavAction({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
}
