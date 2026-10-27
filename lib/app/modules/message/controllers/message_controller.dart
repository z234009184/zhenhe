import 'dart:io';
import 'package:zhenhe/app/data/user_profile_entity.dart';
import 'package:zhenhe/app_session.dart';
import 'package:gal/gal.dart';
import 'package:get/get.dart';
import 'package:path_provider/path_provider.dart';

import '../../../utils/toast_util.dart';

class MessageController extends GetxController {
  // 用户列表（刷新式加载，不再使用 Presence 实时在线状态）
  RxList<UserProfileEntity> onlineUsers = <UserProfileEntity>[].obs;
  RxBool isLoading = true.obs;
  // 当前用户
  UserProfileEntity? currentUser;

  @override
  void onInit() {
    super.onInit();
    refreshUserList();
  }

  /// 刷新用户列表
  Future<void> refreshUserList() async {
    isLoading.value = true;
    try {
      if (!app.isNetworkOK.value) {
        final isOnline = await app.refreshConnectivity(force: true);
        if (!isOnline) {
          logger.w('网络不可用，无法刷新用户列表');
          return;
        }
      }

      if (!app.isLogin()) {
        logger.w('用户未登录，无法刷新用户列表');
        onlineUsers.clear();
        return;
      }

      currentUser = await app.getProfile();
      final rows = await app.supabase.client
          .from('profiles_public')
          .select('id,username,avatar_url,website,gender')
          .order('updated_at', ascending: false)
          .limit(100);
      final users = rows
          .map(
            (row) => UserProfileEntity.fromJson(Map<String, dynamic>.from(row)),
          )
          .toList();

      if (currentUser != null &&
          users.every((user) => user.id != currentUser!.id)) {
        users.insert(0, currentUser!);
      }

      onlineUsers.value = users;
    } catch (e) {
      logger.e('刷新用户列表失败: $e');
      if (currentUser != null) {
        onlineUsers.value = [currentUser!];
      }
    } finally {
      isLoading.value = false;
    }
  }

  // 保存图片到本地
  Future<void> saveImageToLocal(String imageUrl) async {
    try {
      final fileName = 'Zhenhe_${DateTime.now().millisecondsSinceEpoch}.jpg';

      if (GetPlatform.isMobile) {
        // 移动端：使用 gal 保存到相册
        final hasAccess = await Gal.hasAccess();
        if (!hasAccess) {
          await Gal.requestAccess();
          if (!await Gal.hasAccess()) {
            ToastUtil.show('需要相册权限才能保存图片');
            return;
          }
        }

        // 下载图片到临时目录
        final tempDir = await getTemporaryDirectory();
        final filePath = '${tempDir.path}/$fileName';

        final response = await app.http.dioInstance.download(
          imageUrl,
          filePath,
        );
        if (response.statusCode != 200) {
          ToastUtil.show('下载图片失败');
          return;
        }

        // 保存到相册
        await Gal.putImage(filePath);
        ToastUtil.show('图片已保存到相册');

        // 清理临时文件
        try {
          final tempFile = File(filePath);
          if (await tempFile.exists()) {
            await tempFile.delete();
          }
        } catch (_) {}
      } else {
        // 桌面端：保存到下载目录
        final directory = await getDownloadsDirectory();
        if (directory == null) {
          ToastUtil.show('无法访问下载目录');
          return;
        }

        // 创建图片保存目录
        final imageDir = Directory('${directory.path}/Zhenhe/Images');
        if (!await imageDir.exists()) {
          await imageDir.create(recursive: true);
        }

        final filePath = '${imageDir.path}/$fileName';

        final response = await app.http.dioInstance.download(
          imageUrl,
          filePath,
        );
        if (response.statusCode != 200) {
          ToastUtil.show('下载图片失败');
          return;
        }

        ToastUtil.show('图片已保存到: ${imageDir.path}');
      }
    } on GalException catch (e) {
      logger.e('保存图片失败: ${e.type.message}');
      ToastUtil.show('保存图片失败: ${e.type.message}');
    } catch (e) {
      logger.e('保存图片失败: $e');
      ToastUtil.show('保存图片失败');
    }
  }

  @override
  void onClose() {
    logger.i('MessageController onClose');
    currentUser = null;
    super.onClose();
  }
}
