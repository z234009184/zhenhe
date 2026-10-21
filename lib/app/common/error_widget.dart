import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

import '../design/colors/color_font.dart';

class ErrorAnimateWidget extends StatelessWidget {
  final VoidCallback? onPressed;
  const ErrorAnimateWidget({super.key, this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: InkWell(
        onTap: onPressed,
        child: Column(
          children: [
            Expanded(child: Lottie.asset('assets/other/error.json')),
            Text(
              '播放失败\n点击重试或更换片源',
              style: AppTextStyle.bodyLarge.copyWith(fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}
