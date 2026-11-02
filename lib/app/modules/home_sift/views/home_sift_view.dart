import '../../../design/tokens/zh_colors.dart';
import 'package:zhenhe/app/data/movie_info_entity.dart';
import 'package:zhenhe/app/design/colors/color_font.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../../../design/components/zh_icon_button.dart';

import '../../../common/empty_widget.dart';
import '../../../common/loading_widget.dart';
import '../../../common/video_card.dart';
import '../controllers/home_sift_controller.dart';

class HomeSiftView extends GetView<HomeSiftController> {
  const HomeSiftView({super.key});

  List<Widget> tabs(List list) {
    return list.map<Widget>((name) {
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: 10),
        child: Tab(text: name),
      );
    }).toList();
  }

  Widget tabBar(BuildContext context, List list, TabController tabController) {
    return SizedBox(
      height: 30,
      child: TabBar(
        controller: tabController,
        tabAlignment: TabAlignment.start,
        dividerHeight: 0,
        unselectedLabelColor: AppColors.textPrimary,
        labelColor: ZhColors.of(context).onBrand,
        labelStyle: AppTextStyle.bodyLarge,
        labelPadding: const EdgeInsets.symmetric(horizontal: 0),
        indicator: BoxDecoration(
          color: AppColors.primary,
          borderRadius: BorderRadius.all(Radius.circular(10)),
        ),
        isScrollable: true,
        tabs: tabs(list),
        onTap: (index) {
          HapticFeedback.lightImpact();
          if (tabController == controller.areaTabController) {
            controller.areaTabController.index = index;
          }
          if (tabController == controller.yearTabController) {
            controller.yearTabController.index = index;
          }
          if (tabController == controller.tagTabController) {
            controller.tagTabController.index = index;
          }
          if (tabController == controller.typeTabController) {
            controller.typeTabController.index = index;
          }
          if (tabController == controller.sortTabController) {
            controller.sortTabController.index = index;
          }
          controller.page = 0;
          controller.requestData();
        },
      ),
    );
  }

  Widget girdWidget() {
    final count = Get.width ~/ 120;
    return controller.obx(
      (state) {
        return SliverPadding(
          padding: const EdgeInsets.all(10),
          sliver: SliverGrid(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              crossAxisCount: count,
              childAspectRatio: 25 / 40,
            ),
            delegate: SliverChildBuilderDelegate((context, index) {
              MovieInfoEntity movieModel = controller.dataList[index];
              var rate = movieModel.rate;
              if (rate == null || rate.isEmpty) {
                rate = '--';
              }
              return GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: () {},
                child: VideoCard(
                  imgUrl: movieModel.cover,
                  updateText: '评分:$rate',
                  title: movieModel.title,
                ),
              );
            }, childCount: controller.dataList.length),
          ),
        );
      },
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
      appBar: AppBar(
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
        title: Text(controller.title),
        actions: <Widget>[
          ZhIconButton(
            tooltip: '搜索',
            onPressed: () {
              HapticFeedback.lightImpact();
              controller.onJumpSearch();
            },
            icon: Icons.search,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: OrientationBuilder(
        builder: (context, orientation) {
          return CustomScrollView(
            controller: controller.scroll,
            slivers: [
              SliverToBoxAdapter(
                child: Container(
                  margin: const EdgeInsets.all(10),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.cardBackground,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    spacing: 8,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      tabBar(
                        context,
                        controller.tagList,
                        controller.tagTabController,
                      ),
                      tabBar(
                        context,
                        controller.typeList,
                        controller.typeTabController,
                      ),
                      tabBar(
                        context,
                        controller.areaList,
                        controller.areaTabController,
                      ),
                      tabBar(
                        context,
                        controller.yearList,
                        controller.yearTabController,
                      ),
                      tabBar(
                        context,
                        controller.sortList,
                        controller.sortTabController,
                      ),
                    ],
                  ),
                ),
              ),
              girdWidget(),
            ],
          );
        },
      ),
    );
  }
}
