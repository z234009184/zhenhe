import 'package:flutter/material.dart';

class TextFiledContainer extends StatelessWidget {
  final Widget child;
  final Color bgColor;
  const TextFiledContainer({
    super.key,
    required this.child,
    this.bgColor = const Color(0xFF111111),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 50,
      padding: EdgeInsets.symmetric(horizontal: 20, vertical: 0),
      margin: EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(25),
      ),
      child: child,
    );
  }
}
