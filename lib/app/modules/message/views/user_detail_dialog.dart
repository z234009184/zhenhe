import 'package:zhenhe/app/common/cached_network_image_widget.dart';
import 'package:zhenhe/app/data/movie_detail_entity.dart';
import 'package:zhenhe/app/data/user_profile_entity.dart';
import 'package:zhenhe/app/design/colors/color_font.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../app_session.dart';
import '../../../routes/app_pages.dart';
import '../../../services/favorite_service.dart';

class UserDetailDialog extends StatefulWidget {
  final UserProfileEntity user;

  const UserDetailDialog({super.key, required this.user});

  @override
  State<UserDetailDialog> createState() => _UserDetailDialogState();
}

class _UserDetailDialogState extends State<UserDetailDialog> {
  List<MovieDetailEntity> favoriteList = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadFavoriteList();
  }

  Future<void> _loadFavoriteList() async {
    try {
      List<Map<String, dynamic>> mapList = await app.supabase.client
          .from('favorite')
          .select()
          .eq('uuid', widget.user.id);
      favoriteList = mapList
          .map(
            (e) => MovieDetailEntity.fromJson(
              FavoriteService.normalizeFavoriteRecord(
                Map<String, dynamic>.from(e),
              ),
            ),
          )
          .toList();
    } catch (e) {
      logger.e(e.toString());
    } finally {
      setState(() {
        isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppColors.background,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        width: Get.size.width > 500 ? 500 : Get.size.width * 0.9,
        constraints: BoxConstraints(maxHeight: Get.size.height * 0.8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.cardBackground,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(20),
                  topRight: Radius.circular(20),
                ),
              ),
              child: Column(
                children: [
                  CachedNetworkImageAvatar(
                    widget.user.avatarUrl,
                    radius: 50,
                    uuid: widget.user.id,
                  ),
                  const SizedBox(height: 15),
                  Text(
                    widget.user.username,
                    style: AppTextStyle.xiHeadlineMedium,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    // crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        widget.user.gender == 0 ? Icons.female : Icons.male,
                        color: widget.user.gender == 0
                            ? AppColors.primary
                            : AppColors.primary,
                        size: 20,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          widget.user.website.trim(),
                          style: AppTextStyle.bodySmall.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(15),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('收藏列表', style: AppTextStyle.xiBodyLarge),
                    const SizedBox(height: 10),
                    if (isLoading)
                      const Center(child: CircularProgressIndicator())
                    else if (favoriteList.isEmpty)
                      Center(
                        child: Text(
                          '暂无收藏',
                          style: AppTextStyle.bodySmall.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      )
                    else
                      Expanded(
                        child: ListView.builder(
                          itemCount: favoriteList.length,
                          itemBuilder: (context, index) {
                            MovieDetailEntity entity = favoriteList[index];
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: AspectRatio(
                                aspectRatio: 12 / 16,
                                child: CachedNetworkImageWidget(
                                  entity.vodPic ?? '',
                                ),
                              ),
                              title: Text(
                                entity.vodName ?? '',
                                style: AppTextStyle.bodyMedium,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Text(
                                '${entity.vodArea}/${entity.vodLang}/${entity.vodYear}',
                                style: AppTextStyle.labelSmall.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              onTap: () {
                                Get.back();
                                Get.toNamed(
                                  Routes.VIDEO_DETAIL,
                                  arguments: entity,
                                );
                              },
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
