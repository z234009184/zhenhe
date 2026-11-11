import 'package:zhenhe/app/common/cached_network_image_widget.dart';
import 'package:zhenhe/app/utils/toast_util.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../app_session.dart';
import '../../../data/tool_entity.dart';
import '../../../routes/app_pages.dart';

class ToolController extends GetxController {
  List<ToolEntity> dataList = [
    ToolEntity(
      icon: Icon(Icons.timer),
      name: '时间屏幕',
      action: () {
        Get.toNamed(Routes.TIME);
      },
    ),
    ToolEntity(
      icon: Icon(Icons.swap_horiz),
      name: '单位换算',
      action: () {
        Get.toNamed(Routes.UNIT_CONVERTER);
      },
    ),
    ToolEntity(
      icon: Icon(Icons.timer_outlined),
      name: '计时器',
      action: () {
        Get.toNamed(Routes.TIMER);
      },
    ),
    ToolEntity(
      icon: Icon(Icons.message_outlined),
      name: '手持弹幕',
      action: () {
        Get.toNamed(Routes.DANMAKU);
      },
    ),
  ];

  final List<ToolEntity> _initDataList = [
    ToolEntity(
      icon: Icon(Icons.video_collection),
      name: '网页解析',
      action: () {
        final url = 'https://dmplay.knowhub.vip/d?url=';
        Get.toNamed(Routes.SUPER_WEBVIEW, arguments: url);
      },
    ),

    ToolEntity(
      icon: Icon(Icons.video_collection),
      name: '低端影视',
      action: () {
        final url = 'https://ddys.pro/category/movie/';
        Get.toNamed(Routes.SUPER_WEBVIEW, arguments: url);
      },
    ),
    ToolEntity(
      icon: Icon(Icons.video_collection),
      name: '票房数据榜',
      action: () {
        final url = 'https://piaofang.maoyan.com/dashboard';
        Get.toNamed(Routes.SUPER_WEBVIEW, arguments: url);
      },
    ),
  ];

  static void showImageOnWindow(String imgUrl) {
    Get.generalDialog(
      pageBuilder: (ctx, anim1, anim2) {
        double width = Get.size.width > 400 ? 400 : Get.size.width;
        double height = width * 2;
        return GestureDetector(
          onTap: () {
            Get.back();
          },
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: width, maxHeight: height),
              child: CachedNetworkImageWidget(imgUrl),
            ),
          ),
        );
      },
      barrierDismissible: true,
      barrierLabel: '',
    );
  }

  @override
  void onInit() {
    super.onInit();
    requestData();
  }

  Future<void> requestData() async {
    // 审核面只保留本地工具，不加载第三方站点列表。
    if (app.isReviewSurface) return;
    try {
      List<Map<String, dynamic>> listMap = await app.supabase.client
          .from('websides')
          .select()
          .order('id', ascending: true);
      final list = listMap
          .map(
            (e) => ToolEntity(
              icon: Icon(Icons.video_collection),
              name: e['name'],
              action: () {
                final url = e['url'];
                Get.toNamed(Routes.SUPER_WEBVIEW, arguments: url);
              },
            ),
          )
          .toList();
      dataList.insertAll(0, list);
    } on PostgrestException catch (e) {
      dataList.insertAll(0, _initDataList);
      ToastUtil.show(e.message);
    } catch (e) {
      dataList.insertAll(0, _initDataList);
      ToastUtil.show(e.toString());
    } finally {
      update();
    }
  }
}
