import 'package:zhenhe/app/common/login_widget/text_filed_container.dart';
import 'package:zhenhe/app/design/colors/color_font.dart';
import 'package:flutter/material.dart';

class RoundedFiled extends StatelessWidget {
  final TextEditingController? controller;
  final String? hintText;
  final IconData icon;
  final FocusNode? focusNode;
  final Color bgColor;
  final bool obscureText;
  final TextInputType? keyboardType;
  final ValueChanged<String> onChanged;
  const RoundedFiled({
    super.key,
    this.controller,
    this.hintText,
    this.icon = Icons.person,
    this.bgColor = const Color(0xFF111111),
    this.obscureText = false,
    this.focusNode,
    this.keyboardType,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return TextFiledContainer(
      bgColor: bgColor,
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        focusNode: focusNode,
        obscureText: obscureText,
        keyboardType: keyboardType,
        decoration: InputDecoration(
          icon: Icon(icon, color: AppColors.primary),
          hintText: hintText,
          border: InputBorder.none,
          hintStyle: TextStyle(color: AppColors.textSecondary),
          focusColor: AppColors.black,
        ),
      ),
    );
  }
}
