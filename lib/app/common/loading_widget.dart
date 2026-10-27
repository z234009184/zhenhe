import 'package:zhenhe/app/utils/extension.dart';
import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

class LoadingWidget extends StatelessWidget {
  const LoadingWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: IgnorePointer(child: Lottie.asset('assets/other/sandglass.json')),
    );
  }
}

class LoadingCircleWidget extends StatelessWidget {
  const LoadingCircleWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Lottie.asset(
        'assets/other/circle_loading.json',
        width: 120.pt,
        height: 120.pt,
      ),
    );
  }
}
