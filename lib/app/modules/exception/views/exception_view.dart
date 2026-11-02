import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../design/components/zh_icon_button.dart';
import '../../../design/colors/color_font.dart';
import '../../../design/theme/theme_manager.dart';
import '../controllers/exception_controller.dart';

class ExceptionView extends GetView<ExceptionController> {
  const ExceptionView({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: CustomScrollView(
        slivers: [
          _buildSliverAppBar(context),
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

  Widget _buildSliverAppBar(BuildContext context) {
    return SliverAppBar(
      systemOverlayStyle:
          ThemeManager.systemUiOverlayStyleWithStatusBarForeground(
            Theme.of(context).brightness == Brightness.dark
                ? Brightness.light
                : Brightness.dark,
          ),
      expandedHeight: 220.0,
      pinned: true,
      backgroundColor: AppColors.surface,
      leadingWidth: 56,
      leading: Center(
        child: ZhIconButton(
          icon: Icons.arrow_back_rounded,
          tooltip: '返回',
          onPressed: () => Get.back(),
        ),
      ),
      flexibleSpace: FlexibleSpaceBar(
        titlePadding: const EdgeInsets.only(bottom: 16),
        centerTitle: true,
        title: Text(
          '隐私政策',
          style: AppTextStyle.headlineSmall.copyWith(
            color: AppColors.textPrimary,
          ),
        ),
        background: Stack(
          fit: StackFit.expand,
          children: [
            Container(decoration: BoxDecoration(color: AppColors.surface)),
            Positioned(
              right: -50,
              bottom: -50,
              child: Icon(
                Icons.privacy_tip_rounded,
                size: 200,
                color: AppColors.textPrimary.withValues(alpha: 0.1),
              ),
            ),
            Positioned(
              left: 20,
              top: 80,
              child: Icon(
                Icons.policy_rounded,
                size: 80,
                color: AppColors.textPrimary.withValues(alpha: 0.8),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionCard(PrivacyPolicySection section, int index) {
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
