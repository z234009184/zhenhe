import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../../design/colors/color_font.dart';
import '../../controllers/search_controller.dart';

class SearchHeader extends GetView<SearchXController> {
  const SearchHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final hasText = controller.keyWord.value.trim().isNotEmpty;
      return Semantics(
        textField: true,
        label: '影视搜索',
        child: Container(
          height: 46,
          constraints: const BoxConstraints(maxWidth: 720),
          decoration: BoxDecoration(
            color: AppColors.cardBackground,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: controller.focusNode.hasFocus || hasText
                  ? AppColors.primary.withValues(alpha: 0.45)
                  : AppColors.divider,
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: AppColors.textPrimary.withValues(alpha: 0.05),
                blurRadius: 16,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Row(
            children: <Widget>[
              const SizedBox(width: 14),
              Icon(
                Icons.search_rounded,
                size: 21,
                color: hasText ? AppColors.primary : AppColors.textSecondary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: controller.textEditingController,
                  focusNode: controller.focusNode,
                  textInputAction: TextInputAction.search,
                  cursorColor: AppColors.primary,
                  style: AppTextStyle.bodyMedium.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w500,
                  ),
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    isCollapsed: true,
                    hintText: '搜索电影、剧集、动漫或综艺',
                    hintStyle: AppTextStyle.bodyMedium.copyWith(
                      color: AppColors.textTertiary,
                    ),
                  ),
                  onChanged: (value) => controller.keyWord.value = value,
                  onSubmitted: controller.requestResult,
                ),
              ),
              if (hasText)
                IconButton(
                  tooltip: '清空搜索',
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    controller.clearSearch();
                    controller.focusNode.requestFocus();
                  },
                  icon: Icon(
                    Icons.cancel_rounded,
                    size: 19,
                    color: AppColors.textTertiary,
                  ),
                )
              else
                const SizedBox(width: 8),
            ],
          ),
        ),
      );
    });
  }
}
