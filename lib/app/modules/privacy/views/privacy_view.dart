import 'package:flutter/services.dart';
import 'package:zhenhe/app/design/components/zh_icon_button.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../design/colors/color_font.dart';
import '../../../design/theme/theme_manager.dart';
import '../controllers/privacy_controller.dart';

class PrivacyView extends GetView<PrivacyController> {
  const PrivacyView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: CustomScrollView(
        slivers: [
          _buildSliverAppBar(),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate((context, index) {
                final section = controller.sections[index];
                return _buildSectionCard(section, index);
              }, childCount: controller.sections.length),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSliverAppBar() {
    return SliverAppBar(
      systemOverlayStyle:
          ThemeManager.systemUiOverlayStyleWithStatusBarForeground(
            Brightness.light,
          ),
      expandedHeight: 220.0,
      pinned: true,
      backgroundColor: AppColors.primary,
      leadingWidth: 56,
      leading: Center(
        child: Builder(
          builder: (context) => (ModalRoute.of(context)?.canPop ?? false)
              ? ZhIconButton(
                  icon: Icons.arrow_back,
                  tooltip: '返回',
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    Get.back();
                  },
                )
              : const SizedBox.shrink(),
        ),
      ),
      flexibleSpace: FlexibleSpaceBar(
        titlePadding: const EdgeInsets.only(bottom: 16),
        centerTitle: true,
        title: Text(
          '用户协议',
          style: AppTextStyle.headlineSmall.copyWith(color: AppColors.white),
        ),
        background: Stack(
          fit: StackFit.expand,
          children: [
            Container(decoration: BoxDecoration(color: AppColors.primary)),
            Positioned(
              right: -50,
              bottom: -50,
              child: Icon(
                Icons.security_rounded,
                size: 200,
                color: AppColors.white.withValues(alpha: 0.1),
              ),
            ),
            Positioned(
              left: 20,
              top: 80,
              child: Icon(
                Icons.gpp_good_rounded,
                size: 80,
                color: AppColors.white.withValues(alpha: 0.8),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionCard(PrivacySection section, int index) {
    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 20),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: AppColors.divider.withValues(alpha: 0.5),
          width: 1,
        ),
      ),
      color: AppColors.cardBackground,
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              section.title,
              style: index == 0
                  ? AppTextStyle.headlineMedium.copyWith(
                      fontWeight: FontWeight.bold,
                    )
                  : AppTextStyle.headlineSmall.copyWith(
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
            ),
            const SizedBox(height: 16),
            ...section.content.map((line) => _buildContentLine(line)),
          ],
        ),
      ),
    );
  }

  Widget _buildContentLine(String line) {
    line = line.trim();
    if (line.isEmpty) {
      return const SizedBox.shrink();
    }

    final isListItem = line.startsWith('-');
    final isSubTitle = line.endsWith('：');

    TextStyle textStyle;
    EdgeInsets padding;
    Widget? leading;

    if (isListItem) {
      line = line.substring(1).trim();
      textStyle = AppTextStyle.bodyMedium;
      padding = const EdgeInsets.only(left: 8, bottom: 8);
      leading = Icon(
        Icons.check_circle_outline,
        size: 16,
        color: AppColors.success,
      );
    } else if (isSubTitle) {
      textStyle = AppTextStyle.bodyLarge.copyWith(fontWeight: FontWeight.w600);
      padding = const EdgeInsets.only(bottom: 6, top: 8);
      leading = null;
    } else {
      textStyle = AppTextStyle.bodyMedium.copyWith(
        color: AppColors.textSecondary,
        height: 1.6,
      );
      padding = const EdgeInsets.only(bottom: 12);
      leading = null;
    }

    final content = Text(line, style: textStyle);

    return Padding(
      padding: padding,
      child: leading != null
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 4, right: 8),
                  child: leading,
                ),
                Expanded(child: content),
              ],
            )
          : content,
    );
  }
}
