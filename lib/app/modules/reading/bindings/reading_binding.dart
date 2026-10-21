import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:path_provider/path_provider.dart';
import '../../../../app_session.dart';
import '../../../data/reading/reading_book.dart';
import '../../../routes/app_pages.dart';
import '../../../services/reading/reading_store.dart';
import '../../../services/reading/reading_supabase_loader.dart';
import '../../../services/reading/reading_media_loader.dart';
import '../../../services/reading/reading_tts_service.dart';
import '../controllers/comic_reading_session.dart';
import '../controllers/reading_session.dart';
import '../controllers/reading_search_controller.dart';
import '../controllers/reading_detail_controller.dart';
import '../controllers/reading_reader_controller.dart';

class ReadingAuthGuard extends GetMiddleware {
  @override
  RouteSettings? redirect(String? route) {
    if (app.supabase.client.auth.currentUser == null) {
      return const RouteSettings(name: Routes.LOGIN);
    }
    if (app.isReviewing.value) return const RouteSettings(name: Routes.ROOT);
    return null;
  }
}

class ReadingBinding extends Bindings {
  ReadingBinding({this.page = 'home'});
  final String page;
  @override
  void dependencies() {
    if (!Get.isRegistered<ReadingTtsService>()) {
      final client = app.supabase.client;
      Get.put<ReadingTtsService>(
        ReadingTtsService(
          currentUserId: () => client.auth.currentUser?.id,
          identities: client.auth.onAuthStateChange.map(
            (event) => event.session?.user.id,
          ),
          openStore: (userId) async =>
              ReadingStore.open(await getApplicationSupportDirectory(), userId),
          coordinator: app.mediaPlaybackCoordinator,
        ),
        permanent: true,
      );
    }
    if (!Get.isRegistered<ComicReadingSession>()) {
      Get.lazyPut<ComicReadingSession>(() {
        final client = app.supabase.client;
        final user = client.auth.currentUser;
        if (user == null) throw StateError('阅读需要登录');
        return ComicReadingSession(
          userId: user.id,
          currentUserId: () => client.auth.currentUser?.id,
          identities: client.auth.onAuthStateChange.map(
            (event) => event.session?.user.id,
          ),
          loadSources: ReadingMediaLoader(client, user.id).call,
          openStore: () async => ReadingStore.open(
            await getApplicationSupportDirectory(),
            user.id,
          ),
        );
      });
    }
    if (!Get.isRegistered<ReadingSession>()) {
      Get.lazyPut<ReadingSession>(() {
        final client = app.supabase.client;
        final user = client.auth.currentUser;
        if (user == null) throw StateError('阅读需要登录');
        return ReadingSession(
          userId: user.id,
          currentUserId: () => client.auth.currentUser?.id,
          identities: client.auth.onAuthStateChange.map(
            (event) => event.session?.user.id,
          ),
          loader: ReadingSupabaseLoader(client, user.id).call,
          openStore: () async => ReadingStore.open(
            await getApplicationSupportDirectory(),
            user.id,
          ),
        );
      });
    }
    if (page == 'search') {
      Get.lazyPut(() => ReadingSearchController(Get.find<ReadingSession>()));
    }
    if (page == 'detail') {
      Get.lazyPut(
        () => ReadingDetailController(
          Get.find<ReadingSession>(),
          Get.arguments is ReadingBook ? Get.arguments as ReadingBook : null,
        ),
      );
    }
    if (page == 'reader') {
      Get.lazyPut(
        () => ReadingReaderController(
          Get.find<ReadingSession>(),
          Get.arguments is String ? Get.arguments as String : null,
        ),
      );
    }
  }
}
