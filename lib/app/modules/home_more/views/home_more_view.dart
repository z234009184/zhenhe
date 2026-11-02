import '../../../design/tokens/zh_colors.dart';
import 'package:flutter/services.dart';
import 'package:zhenhe/app/data/movie_info_entity.dart';
import 'package:flutter/material.dart';

import 'package:get/get.dart';

import '../../../common/cached_network_image_widget.dart';
import '../../../design/colors/color_font.dart';
import '../../../common/empty_widget.dart';
import '../../../common/loading_widget.dart';
import '../../../common/video_card.dart';
import '../../../design/components/zh_icon_button.dart';
import '../controllers/home_more_controller.dart';

class HomeMoreView extends GetView<HomeMoreController> {
  const HomeMoreView({super.key});

  Widget body() {
    final count = Get.width ~/ 120;
    return controller.obx(
      (dataList) => SliverGrid(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          crossAxisCount: count,
          childAspectRatio: 25 / 40,
        ),
        delegate: SliverChildBuilderDelegate((context, index) {
          MovieInfoEntity movieModel = controller.dataList[index];
          return GestureDetector(
            onTap: () async {},
            child: VideoCard(
              imgUrl: movieModel.cover,
              updateText: '评分:${movieModel.rate ?? '-'}',
              title: movieModel.title,
            ),
          );
        }, childCount: controller.dataList.length),
      ),

      onLoading: SliverFillRemaining(child: const LoadingWidget()),
      onError: (err) => SliverFillRemaining(
        child: EmptyWidget(onPressed: controller.requestData),
      ),
      onEmpty: SliverFillRemaining(
        child: EmptyWidget(onPressed: controller.requestData),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: CustomScrollView(
        controller: controller.scroll,
        slivers: [
          SliverAppBar(
            centerTitle: true,
            leadingWidth: 56,
            leading: Center(
              child: ModalRoute.of(context)?.canPop == true
                  ? ZhIconButton(
                      icon: Icons.arrow_back_ios_new_rounded,
                      tooltip: '返回',
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        Get.back();
                      },
                    )
                  : const SizedBox.shrink(),
            ),
            floating: true,
            snap: false,
            pinned: true,
            expandedHeight: 150,
            flexibleSpace: FlexibleSpaceBar(
              titlePadding: EdgeInsetsDirectional.only(start: 0, bottom: 16),
              title: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.of(context).size.width - 140,
                ),
                child: Text(
                  controller.tag,
                  style: AppTextStyle.headlineMedium,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              centerTitle: true,
              background: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  GetBuilder<HomeMoreController>(
                    builder: (controller) =>
                        CachedNetworkImageWidget(controller.appBarImg),
                  ),
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            ZhColors.of(context).scrim,
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              stretchModes: const <StretchMode>[
                StretchMode.blurBackground,
                StretchMode.fadeTitle,
              ],
            ),
          ),
          SliverPadding(padding: EdgeInsets.all(10), sliver: body()),
        ],
      ),
    );
  }
}
