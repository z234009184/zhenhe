import 'package:zhenhe/app/design/colors/color_font.dart';
import 'package:zhenhe/app/data/movie_detail_entity.dart';
import 'package:zhenhe/app/utils/app_util.dart';
import 'package:flutter/material.dart';
import 'package:flutter_html/flutter_html.dart';

/// 影视内容详情组件
/// 包含简介、演员、导演、编剧等信息
class MovieContentWidget extends StatelessWidget {
  final MovieDetailEntity movieEntity;

  const MovieContentWidget({super.key, required this.movieEntity});

  String getString(String? obj) {
    return AppUtil.isEmpty(obj) ? '--' : obj!;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // 简介区域
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.background.withOpacity(0.3),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: AppColors.textSecondary.withOpacity(0.1),
              width: 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.description_outlined,
                      color: AppColors.primary,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '剧情简介',
                    style: AppTextStyle.xiHeadlineSmall.copyWith(
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Html(
                data: getString(movieEntity.vodContent),
                style: {
                  "p": Style(
                    padding: HtmlPaddings.zero,
                    color: AppColors.textPrimary,
                    backgroundColor: AppColors.transparent,
                    fontSize: FontSize.medium,
                    lineHeight: const LineHeight(1.5),
                  ),
                  "span": Style(
                    padding: HtmlPaddings.zero,
                    color: AppColors.textPrimary,
                    backgroundColor: AppColors.transparent,
                    fontSize: FontSize.medium,
                  ),
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 15),

        // 演员区域
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.background.withOpacity(0.3),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: AppColors.textSecondary.withOpacity(0.1),
              width: 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.people_outlined,
                      color: AppColors.primary,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '演职员',
                    style: AppTextStyle.xiHeadlineSmall.copyWith(
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                '演员: ${getString(movieEntity.vodActor)} \n导演: ${getString(movieEntity.vodDirector)} \n编剧: ${getString(movieEntity.vodWriter)}',
                style: AppTextStyle.bodyMedium.copyWith(
                  color: AppColors.textPrimary,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 15),
      ],
    );
  }
}
