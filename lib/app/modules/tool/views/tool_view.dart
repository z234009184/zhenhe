import 'dart:math';

import 'package:zhenhe/app/data/tool_entity.dart';
import 'package:zhenhe/app/design/theme/theme_manager.dart';
import 'package:zhenhe/app/design/colors/app_colors.dart';
import 'package:zhenhe/app/design/colors/color_font.dart' as AppTextStyle;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:get/get.dart';

import '../../../routes/app_pages.dart';
import '../../../common/liquid_glass_widget.dart';
import '../../../common/power_aware_lottie.dart';
import '../controllers/tool_controller.dart';

class ToolView extends GetView<ToolController> {
  const ToolView({super.key});
  @override
  // TODO: implement controller
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: GetBuilder<ToolController>(
        builder: (controller) {
          return LayoutBuilder(
            builder: (context, cons) {
              final expandedHeight = min(
                cons.maxWidth / 375 * 200,
                200,
              ).toDouble();
              return Stack(
                fit: StackFit.expand,
                children: [
                  // 背景动画
                  PowerAwareLottie.asset(
                    ThemeManager.currentBrightness.value == Brightness.dark
                        ? 'assets/other/background_lottie.json'
                        : 'assets/other/anim_white_bg.json',
                    fit: BoxFit.cover,
                    key: ValueKey(ThemeManager.currentBrightness.value),
                  ),
                  CustomScrollView(
                    physics: const BouncingScrollPhysics(),
                    slivers: [
                      // 美化的AppBar
                      SliverAppBar(
                        centerTitle: true,
                        floating: false,
                        pinned: true,
                        snap: false,
                        stretch: true,
                        backgroundColor: AppColors.background,
                        elevation: 0,
                        leadingWidth: 56,
                        leading: const Center(child: LiquidGlassBackButton()),
                        actions: [
                          LiquidGlassButton(
                            isNavigationAction: true,
                            semanticLabel: '消息',
                            sfSymbol: 'groups.fill',
                            icon: Icons.groups_rounded,
                            onTap: () {
                              HapticFeedback.lightImpact();
                              Get.toNamed(Routes.MESSAGE);
                            },
                          ),
                          const SizedBox(width: 16),
                        ],
                        expandedHeight: expandedHeight,
                        flexibleSpace: FlexibleSpaceBar(
                          titlePadding: const EdgeInsetsDirectional.only(
                            start: 0,
                            bottom: 20,
                          ),
                          title: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  AppColors.primary.withValues(alpha: 0.9),
                                  AppColors.secondary.withValues(alpha: 0.8),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(25),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.primary.withValues(
                                    alpha: 0.3,
                                  ),
                                  blurRadius: 15,
                                  offset: const Offset(0, 5),
                                ),
                              ],
                            ),
                            child: Text(
                              '帧盒文音工具箱',
                              style: AppTextStyle.AppTextStyle.headlineSmall
                                  .copyWith(
                                    color: AppColors.white,
                                    fontWeight: FontWeight.bold,
                                    shadows: [
                                      Shadow(
                                        color: AppColors.black.withValues(
                                          alpha: 0.3,
                                        ),
                                        offset: const Offset(0, 2),
                                        blurRadius: 4,
                                      ),
                                    ],
                                  ),
                            ),
                          ),
                          centerTitle: true,
                          background: Stack(
                            fit: StackFit.expand,
                            children: <Widget>[
                              PowerAwareLottie.asset(
                                'assets/other/beautiful_bg.json',
                                fit: BoxFit.cover,
                              ),

                              // Positioned.fill(
                              //   child: Container(
                              //     decoration: BoxDecoration(
                              //       gradient: LinearGradient(
                              //         begin: Alignment.topCenter,
                              //         end: Alignment.bottomCenter,
                              //         colors: AppColors.maskGradient,
                              //       ),
                              //     ),
                              //   ),
                              // ),
                              // 添加毛玻璃效果
                            ],
                          ),
                          stretchModes: const <StretchMode>[
                            StretchMode.blurBackground,
                            StretchMode.fadeTitle,
                          ],
                        ),
                      ),
                      // 工具列表
                      SliverSafeArea(
                        top: false,
                        bottom: true,
                        left: false,
                        right: false,
                        sliver: SliverPadding(
                          padding: const EdgeInsets.all(20),
                          sliver: SliverGrid(
                            delegate: SliverChildBuilderDelegate((ctx, index) {
                              ToolEntity entity = controller.dataList[index];
                              return _buildToolCard(entity, index);
                            }, childCount: controller.dataList.length),
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 3,
                                  mainAxisSpacing: 16,
                                  crossAxisSpacing: 16,
                                  mainAxisExtent: 160,
                                ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              );
            },
          );
        },
        init: controller,
      ),
    );
  }

  /// 构建工具卡片
  Widget _buildToolCard(ToolEntity entity, int index) {
    return TweenAnimationBuilder<double>(
      duration: Duration(milliseconds: 400 + (index * 150)),
      tween: Tween(begin: 0.0, end: 1.0),
      curve: Curves.easeOutBack,
      builder: (context, value, child) {
        return Transform.translate(
          offset: Offset(0, 30 * (1 - value.clamp(0.0, 1.0))),
          child: Transform.scale(
            scale: 0.8 + (0.2 * value.clamp(0.0, 1.0)),
            child: Opacity(opacity: value.clamp(0.0, 1.0), child: child),
          ),
        );
      },
      child: GestureDetector(
        onTap: () {
          HapticFeedback.lightImpact();
          entity.action();
        },
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: AppColors.primary.withValues(alpha: 0.2),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withValues(alpha: 0.1),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
              BoxShadow(
                color: AppColors.mask.withValues(alpha: 0.05),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: null, // 使用外层的GestureDetector
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding: const EdgeInsets.all(5),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // 图标容器 - 带渐变背景
                    TweenAnimationBuilder<double>(
                      duration: Duration(milliseconds: 600 + (index * 100)),
                      tween: Tween(begin: 0.0, end: 1.0),
                      curve: Curves.easeOutCubic,
                      builder: (context, iconValue, child) {
                        return Transform.scale(
                          scale: iconValue.clamp(0.0, 1.0),
                          child: Container(
                            width: 60,
                            height: 60,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  AppColors.primary.withValues(alpha: 0.2),
                                  AppColors.secondary.withValues(alpha: 0.15),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: AppColors.primary.withValues(alpha: 0.3),
                                width: 1,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.primary.withValues(
                                    alpha: 0.2,
                                  ),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Icon(
                              entity.icon.icon,
                              color: AppColors.primary,
                              size: 28,
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    // 工具名称 - 带动画
                    TweenAnimationBuilder<double>(
                      duration: Duration(milliseconds: 800 + (index * 100)),
                      tween: Tween(begin: 0.0, end: 1.0),
                      curve: Curves.easeOutCubic,
                      builder: (context, textValue, child) {
                        return Opacity(
                          opacity: textValue.clamp(0.0, 1.0),
                          child: Transform.translate(
                            offset: Offset(
                              0,
                              10 * (1 - textValue.clamp(0.0, 1.0)),
                            ),
                            child: Text(
                              entity.name,
                              style: AppTextStyle.AppTextStyle.bodyMedium
                                  .copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textPrimary,
                                    shadows: [
                                      Shadow(
                                        color: AppColors.textPrimary.withValues(
                                          alpha: 0.1,
                                        ),
                                        offset: const Offset(0, 1),
                                        blurRadius: 2,
                                      ),
                                    ],
                                  ),
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 8),
                    // 装饰性小点
                    TweenAnimationBuilder<double>(
                      duration: Duration(milliseconds: 1000 + (index * 100)),
                      tween: Tween(begin: 0.0, end: 1.0),
                      curve: Curves.easeOutCubic,
                      builder: (context, dotValue, child) {
                        return Opacity(
                          opacity: dotValue.clamp(0.0, 1.0),
                          child: Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.6),
                              shape: BoxShape.circle,
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
