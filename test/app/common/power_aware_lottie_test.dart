import 'package:zhenhe/app/common/power_aware_lottie.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Widget buildSubject({
    bool disableAnimations = false,
    ValueChanged<bool>? onAnimationStateChanged,
  }) {
    return MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: disableAnimations),
        child: Center(
          child: PowerAwareLottie.asset(
            'assets/other/welcome.json',
            activeDuration: const Duration(seconds: 4),
            onAnimationStateChanged: onAnimationStateChanged,
          ),
        ),
      ),
    );
  }

  testWidgets('装饰动画累计播放 4 秒后停止', (tester) async {
    final states = <bool>[];
    await tester.pumpWidget(buildSubject(onAnimationStateChanged: states.add));
    await tester.pump(const Duration(milliseconds: 100));

    expect(states, contains(true));

    await tester.pump(const Duration(seconds: 4));
    expect(states.last, isFalse);
  });

  testWidgets('系统减少动态效果开启时不启动动画', (tester) async {
    final states = <bool>[];
    await tester.pumpWidget(
      buildSubject(
        disableAnimations: true,
        onAnimationStateChanged: states.add,
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(states, isNot(contains(true)));
  });

  testWidgets('进入后台立即停止，回到前台后继续剩余时长', (tester) async {
    final states = <bool>[];
    await tester.pumpWidget(buildSubject(onAnimationStateChanged: states.add));
    await tester.pump(const Duration(milliseconds: 100));
    expect(states.last, isTrue);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    expect(states.last, isFalse);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(states.last, isTrue);
  });
}
