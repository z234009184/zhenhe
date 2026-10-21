import 'package:get/get.dart';
import '../controllers/music_player_controller.dart';
import '../controllers/music_browse_controller.dart';
import '../services/music_api_service.dart';
import '../services/music_audio_service.dart';
import '../services/music_storage_service.dart';
import '../services/music_download_service.dart';

/// 音乐播放器模块绑定
class MusicPlayerBinding extends Bindings {
  @override
  void dependencies() {
    // 注册服务（如果尚未注册）
    if (!Get.isRegistered<MusicStorageService>()) {
      Get.put(MusicStorageService(), permanent: true);
    }
    if (!Get.isRegistered<MusicApiService>()) {
      Get.put(MusicApiService(), permanent: true);
    }
    if (!Get.isRegistered<MusicAudioService>()) {
      Get.put(MusicAudioService(), permanent: true);
    }
    if (!Get.isRegistered<MusicDownloadService>()) {
      Get.put(MusicDownloadService(), permanent: true);
    }

    // 注册控制器
    if (!Get.isRegistered<MusicPlayerController>()) {
      Get.lazyPut<MusicPlayerController>(() => MusicPlayerController());
    }
    if (!Get.isRegistered<MusicBrowseController>()) {
      Get.lazyPut<MusicBrowseController>(() => MusicBrowseController());
    }
  }
}

/// 初始化音乐播放器全局服务
/// 在应用启动时调用
Future<void> initMusicServices() async {
  // 注册全局服务
  Get.put(MusicStorageService(), permanent: true);
  Get.put(MusicApiService(), permanent: true);
  Get.put(MusicAudioService(), permanent: true);
  Get.put(MusicDownloadService(), permanent: true);
}
