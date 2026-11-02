import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'dart:async';
import 'dart:math' as math;

import '../../../design/colors/color_font.dart';
import '../controllers/time_controller.dart';

class FliqioClockView extends GetView<TimeController> {
  const FliqioClockView({super.key});

  @override
  Widget build(BuildContext context) {
    return GetX<TimeController>(
      builder: (controller) {
        return Scaffold(
          extendBodyBehindAppBar: true,
          appBar: controller.isShowNavBar.isFalse
              ? null
              : AppBar(
                  backgroundColor: Colors.transparent,
                  elevation: 0,
                  actions: [
                    IconButton(
                      tooltip: '切换时钟样式',
                      onPressed: controller.onSwitchClock,
                      icon: Icon(Icons.refresh, color: AppColors.textPrimary),
                    ),
                  ],
                ),
          backgroundColor: AppColors.background,
          body: SafeArea(
            child: InkWell(
              onTap: () {
                controller.onTapShowNavBar();
              },
              child: Column(
                children: [
                  // 主时钟区域
                  Expanded(
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // 翻页时钟
                            FliqioClock(isDigit: controller.isDigit.value),

                            if (controller.isShowNavBar.value) ...[
                              const SizedBox(height: 30),

                              // 底部信息
                              Text(
                                '轻触屏幕隐藏/显示控制栏',
                                style: AppTextStyle.bodySmall.copyWith(
                                  color: AppColors.textTertiary,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  String _formatDate(DateTime dateTime) {
    const months = [
      '一月',
      '二月',
      '三月',
      '四月',
      '五月',
      '六月',
      '七月',
      '八月',
      '九月',
      '十月',
      '十一月',
      '十二月',
    ];
    const weekdays = ['星期一', '星期二', '星期三', '星期四', '星期五', '星期六', '星期日'];

    return '${weekdays[dateTime.weekday - 1]}, ${months[dateTime.month - 1]} ${dateTime.day}';
  }
}

class FliqioClock extends StatefulWidget {
  final bool isDigit;

  const FliqioClock({super.key, required this.isDigit});

  @override
  State<FliqioClock> createState() => _FliqioClockState();
}

class _FliqioClockState extends State<FliqioClock> {
  late Timer _timer;
  DateTime _currentTime = DateTime.now();

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final newTime = DateTime.now();
      if (newTime.minute != _currentTime.minute) {
        if (mounted) {
          setState(() {
            _currentTime = newTime;
          });
        }
      }
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isDigit) {
      return _buildFliqioStyle();
    } else {
      return _buildAnalogClock();
    }
  }

  Widget _buildFliqioStyle() {
    return LayoutBuilder(
      builder: (ctx, cons) {
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // 小时
            _buildFlipDigit(
              value: _currentTime.hour.toString().padLeft(2, '0'),
            ),

            // 分钟
            _buildFlipDigit(
              value: _currentTime.minute.toString().padLeft(2, '0'),
            ),
          ],
        );
      },
    );
  }

  Widget _buildFlipDigit({required String value}) {
    return Container(
      width: Get.width / 4,
      height: 250,
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.mask,
            blurRadius: 25,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Center(
        child: Stack(
          children: [
            // 数字显示
            Text(
              value,
              style: TextStyle(
                fontSize: Get.width / 6,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
                fontFeatures: const [FontFeature.tabularFigures()],
                height: 1.0,
                letterSpacing: 2.0,
              ),
            ),

            // 垂直中间分割线
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              bottom: 0,
              child: Center(
                child: Container(
                  width: double.infinity,
                  height: 4,
                  color: AppColors.cardBackground,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAnalogClock() {
    return CustomPaint(
      size: const Size(300, 300),
      painter: AnalogClockPainter(_currentTime),
    );
  }
}

class AnalogClockPainter extends CustomPainter {
  final DateTime time;

  AnalogClockPainter(this.time);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 20;

    // 绘制外圆
    final outerPaint = Paint()
      ..color = AppColors.primary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;

    canvas.drawCircle(center, radius, outerPaint);

    // 绘制刻度
    final tickPaint = Paint()
      ..color = AppColors.textSecondary
      ..strokeWidth = 2;

    for (int i = 0; i < 60; i++) {
      final angle = (i * 6) * math.pi / 180;
      final startRadius = i % 5 == 0 ? radius - 15 : radius - 8;
      final endRadius = radius - 5;

      final startX = center.dx + startRadius * math.cos(angle - math.pi / 2);
      final startY = center.dy + startRadius * math.sin(angle - math.pi / 2);
      final endX = center.dx + endRadius * math.cos(angle - math.pi / 2);
      final endY = center.dy + endRadius * math.sin(angle - math.pi / 2);

      canvas.drawLine(Offset(startX, startY), Offset(endX, endY), tickPaint);
    }

    // 绘制数字
    final textPainter = TextPainter(
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    );

    for (int i = 1; i <= 12; i++) {
      final angle = (i * 30) * math.pi / 180;
      final textRadius = radius - 35;
      final textX = center.dx + textRadius * math.cos(angle - math.pi / 2);
      final textY = center.dy + textRadius * math.sin(angle - math.pi / 2);

      textPainter.text = TextSpan(
        text: i.toString(),
        style: TextStyle(
          color: AppColors.textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
      );
      textPainter.layout();
      textPainter.paint(
        canvas,
        Offset(textX - textPainter.width / 2, textY - textPainter.height / 2),
      );
    }

    // 绘制指针
    final hourAngle =
        ((time.hour % 12) + time.minute / 60) * 30 * math.pi / 180;
    final minuteAngle = time.minute * 6 * math.pi / 180;
    final secondAngle = time.second * 6 * math.pi / 180;

    // 时针
    final hourPaint = Paint()
      ..color = AppColors.textPrimary
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(
      center,
      Offset(
        center.dx + (radius - 60) * math.cos(hourAngle - math.pi / 2),
        center.dy + (radius - 60) * math.sin(hourAngle - math.pi / 2),
      ),
      hourPaint,
    );

    // 分针
    final minutePaint = Paint()
      ..color = AppColors.textPrimary
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(
      center,
      Offset(
        center.dx + (radius - 40) * math.cos(minuteAngle - math.pi / 2),
        center.dy + (radius - 40) * math.sin(minuteAngle - math.pi / 2),
      ),
      minutePaint,
    );

    // 秒针
    final secondPaint = Paint()
      ..color = AppColors.primary
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(
      center,
      Offset(
        center.dx + (radius - 20) * math.cos(secondAngle - math.pi / 2),
        center.dy + (radius - 20) * math.sin(secondAngle - math.pi / 2),
      ),
      secondPaint,
    );

    // 中心点
    final centerPaint = Paint()
      ..color = AppColors.primary
      ..style = PaintingStyle.fill;

    canvas.drawCircle(center, 8, centerPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return true;
  }
}
