import 'package:zhenhe/app/design/colors/app_colors.dart';
import 'package:zhenhe/app/design/colors/color_font.dart' as AppTextStyle;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../design/components/zh_icon_button.dart';
import '../controllers/app_lock_controller.dart';

class AppLockView extends GetView<AppLockController> {
  const AppLockView({super.key});

  @override
  Widget build(BuildContext context) {
    final canBack = controller.mode != AppLockMode.unlock || controller.canPop;
    return PopScope(
      canPop: canBack,
      child: CupertinoPageScaffold(
        backgroundColor: AppColors.background,
        navigationBar: canBack
            ? CupertinoNavigationBar(
                backgroundColor: AppColors.background,
                leading: ZhIconButton(
                  icon: Icons.arrow_back_rounded,
                  tooltip: '返回',
                  onPressed: () => Get.back(),
                ),
              )
            : null,
        child: SafeArea(
          child: Obx(() {
            final title = _title(controller);
            return Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const SizedBox(height: 40),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.black,
                    borderRadius: BorderRadius.all(Radius.circular(10)),
                  ),
                  child: Image.asset(
                    'assets/images/app_logo.png',
                    width: 48,
                    height: 48,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  title,
                  style: AppTextStyle.AppTextStyle.headlineSmall.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 20),
                _ShakeDots(controller: controller),
                const SizedBox(height: 24),
                Expanded(child: SizedBox()),
                _buildKeypad(),
                const SizedBox(height: 24),
              ],
            );
          }),
        ),
      ),
    );
  }

  String _title(AppLockController c) {
    if (c.mode == AppLockMode.unlock) return '请输入密码';
    if (c.mode == AppLockMode.set) {
      return c.step.value == 'confirm_new' ? '请再次输入密码' : '请设置 4 位密码';
    }
    if (c.mode == AppLockMode.change) {
      if (c.step.value == 'verify_old') return '请输入当前密码';
      if (c.step.value == 'confirm_new') return '请再次输入新密码';
      return '请输入新密码';
    }
    return '';
  }

  Widget _buildDots(int filled) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(4, (i) {
        final isFilled = i < filled;
        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 8),
          width: 18,
          height: 18,
          decoration: BoxDecoration(
            color: isFilled ? AppColors.textPrimary : AppColors.divider,
            shape: BoxShape.circle,
          ),
        );
      }),
    );
  }

  Widget _buildKeypad() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        children: [
          _row(['1', '2', '3']),
          const SizedBox(height: 16),
          _row(['4', '5', '6']),
          const SizedBox(height: 16),
          _row(['7', '8', '9']),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _actionButton(Icons.backspace_outlined, controller.onBackspace),
              const SizedBox(width: 20),
              _digit('0'),
              const SizedBox(width: 20),
              SizedBox(width: _buttonSize),
            ],
          ),
        ],
      ),
    );
  }

  Widget _row(List<String> digits) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: digits
          .map(
            (d) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: _digit(d),
            ),
          )
          .toList(),
    );
  }

  Widget _digit(String d) {
    return CupertinoButton(
      padding: EdgeInsets.zero,
      onPressed: () => controller.onDigit(d),
      child: Container(
        width: _buttonSize,
        height: _buttonSize,
        decoration: BoxDecoration(
          color: AppColors.cardBackground,
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: Text(d, style: AppTextStyle.AppTextStyle.displaySmall),
      ),
    );
  }

  Widget _actionButton(IconData icon, VoidCallback onTap) {
    return CupertinoButton(
      padding: EdgeInsets.zero,
      onPressed: onTap,
      child: Container(
        width: _buttonSize,
        height: _buttonSize,
        decoration: BoxDecoration(
          color: AppColors.cardBackground,
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: Icon(icon, color: AppColors.textPrimary),
      ),
    );
  }

  double get _buttonSize => 80;
}

class _ShakeDots extends StatefulWidget {
  final AppLockController controller;
  const _ShakeDots({required this.controller});
  @override
  State<_ShakeDots> createState() => _ShakeDotsState();
}

class _ShakeDotsState extends State<_ShakeDots>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;
  late final Worker _errorWorker;
  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _animation = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0, end: -10), weight: 1),
      TweenSequenceItem(tween: Tween(begin: -10, end: 10), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 10, end: -6), weight: 2),
      TweenSequenceItem(tween: Tween(begin: -6, end: 6), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 6, end: 0), weight: 2),
    ]).animate(_controller);
    _errorWorker = ever(widget.controller.errorTick, (_) {
      _controller.forward(from: 0);
    });
  }

  @override
  void dispose() {
    _errorWorker.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final filled = widget.controller.pin.value.length;
      return AnimatedBuilder(
        animation: _animation,
        builder: (context, child) {
          return Transform.translate(
            offset: Offset(_animation.value, 0),
            child: child,
          );
        },
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(4, (i) {
            final isFilled = i < filled;
            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 8),
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                color: isFilled ? AppColors.textPrimary : AppColors.divider,
                shape: BoxShape.circle,
              ),
            );
          }),
        ),
      );
    });
  }
}
