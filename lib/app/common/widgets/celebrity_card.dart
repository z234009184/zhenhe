import 'package:zhenhe/app/common/cached_network_image_widget.dart';
import 'package:zhenhe/app/data/douban_movie_detail_entity.dart';
import 'package:zhenhe/app/design/colors/color_font.dart';
import 'package:zhenhe/app/routes/app_pages.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// 演职员卡片组件
class CelebrityCard extends StatelessWidget {
  final DoubanCelebritySimple celebrity;

  const CelebrityCard({super.key, required this.celebrity});

  @override
  Widget build(BuildContext context) {
    final celebrityId = celebrity.id?.trim() ?? '';
    final avatar = celebrity.avatar?.trim() ?? '';
    final name = celebrity.name?.trim() ?? '';
    final roleTitle = celebrity.roleTitle?.trim() ?? '';
    final role = celebrity.role?.trim() ?? '';

    return GestureDetector(
      onTap: () {
        if (celebrityId.isNotEmpty && celebrityId != '0') {
          Get.toNamed(
            Routes.CELEBRITY_DETAIL,
            arguments: {
              'celebrityId': celebrityId,
              'celebrityName': name,
              'celebrityAvatar': avatar,
            },
          );
        }
      },
      child: Container(
        margin: const EdgeInsets.only(right: 12),
        width: 100, // 限制整体宽度与头像一致
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // 头像
            if (avatar.isNotEmpty)
              CachedNetworkImageWidget(
                avatar,
                width: 100,
                height: 140,
                borderRadius: 10,
              )
            else
              Container(
                width: 100,
                height: 140,
                decoration: BoxDecoration(
                  color: AppColors.cardBackground,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.person_outline_rounded,
                  color: AppColors.textTertiary,
                  size: 42,
                ),
              ),

            const SizedBox(height: 8),

            // 姓名 - 最多2行
            SizedBox(
              width: 100, // 确保不超出头像宽度
              child: Text(
                name.isEmpty ? '未知影人' : name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: AppTextStyle.bodySmall.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w500,
                  fontSize: 10,
                ),
              ),
            ),

            const SizedBox(height: 4),

            // 角色/职位 - 最多2行
            if (roleTitle.isNotEmpty)
              SizedBox(
                width: 100, // 确保不超出头像宽度
                child: Text(
                  roleTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: AppTextStyle.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                    fontSize: 8,
                  ),
                ),
              )
            else if (role.isNotEmpty)
              SizedBox(
                width: 100, // 确保不超出头像宽度
                child: Text(
                  role,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: AppTextStyle.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                    fontSize: 8, // 行高控制
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
