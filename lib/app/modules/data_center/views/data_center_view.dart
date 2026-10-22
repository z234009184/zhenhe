import 'package:zhenhe/app/design/colors/color_font.dart';
import 'package:flutter/material.dart';

import 'package:get/get.dart';
import '../../../common/liquid_glass_widget.dart';

import '../controllers/data_center_controller.dart';

class DataCenterView extends GetView<DataCenterController> {
  const DataCenterView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('公开数据'),
        centerTitle: true,
        leadingWidth: 56,
        leading: const Center(child: LiquidGlassBackButton()),
      ),
      body: GetBuilder<DataCenterController>(
        builder: (controller) {
          return ListView(
            padding: const EdgeInsets.all(15),
            children: [
              ListTile(
                title: Text('总用户数(人)', style: AppTextStyle.xiBodyLarge),
                trailing: Text(
                  '${controller.entity.accounts}',
                  style: AppTextStyle.bodyMedium,
                ),
              ),
              ListTile(
                title: Text('平均日活(人)', style: AppTextStyle.xiBodyLarge),
                trailing: Text(
                  '${(controller.entity.accounts / 30).floor()}',
                  style: AppTextStyle.bodyMedium,
                ),
              ),
              ListTile(
                title: Text('花费金额(总)', style: AppTextStyle.xiBodyLarge),
                trailing: Text(
                  '${controller.entity.cost}',
                  style: AppTextStyle.bodyMedium,
                ),
              ),
              ListTile(
                title: Text('收到打赏(总)', style: AppTextStyle.xiBodyLarge),
                trailing: Text(
                  '${controller.entity.income}',
                  style: AppTextStyle.bodyMedium,
                ),
              ),
              ListTile(
                title: Text('可用资源(个)', style: AppTextStyle.xiBodyLarge),
                trailing: Text(
                  '${controller.entity.resourceCount}',
                  style: AppTextStyle.bodyMedium,
                ),
              ),
              ListTile(
                title: Text('影视数量(个)', style: AppTextStyle.xiBodyLarge),
                trailing: Text(
                  controller.entity.movieCount,
                  style: AppTextStyle.bodyMedium,
                ),
              ),
              ListTile(
                title: Text('公众号粉丝数(人)', style: AppTextStyle.xiBodyLarge),
                trailing: Text(
                  '${controller.entity.wechatCount}',
                  style: AppTextStyle.bodyMedium,
                ),
              ),

              Padding(
                padding: const EdgeInsets.all(15.0),
                child: Text(
                  '以上数据为预估数据, 每周更新',
                  style: AppTextStyle.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
