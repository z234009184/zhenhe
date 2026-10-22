import 'dart:async';

import 'package:zhenhe/app/data/movie_detail_entity.dart';
import 'package:zhenhe/app/modules/short_video/controllers/short_drama_player_controller.dart';
import 'package:zhenhe/app/services/screen_awake_service.dart';
import 'package:zhenhe/app/services/short_drama_repository.dart';
import 'package:zhenhe/app_session.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('退出中断正在解析的请求，随后销毁不会恢复解析或播放器', () async {
    app = AppSession();
    final repository = _PendingRepository();
    final controller = ShortDramaPlayerController(
      repository: repository,
      screenAwakeService: ScreenAwakeService(toggle: (_) async {}),
    );
    final initializing = controller.initialize(drama: MovieDetailEntity());
    final token = await repository.started.future;
    expect(token.isCancelled, isFalse);

    await controller.prepareToLeaveTab();
    await initializing;
    final cancellation = await token.whenCancel;
    expect(cancellation.type, DioExceptionType.cancel);
    expect(cancellation.error, '离开短剧页面');
    controller.onClose();
    await controller.initialize(drama: MovieDetailEntity());

    expect(token.cancelError, same(cancellation));
    expect(repository.resolveCount, 1);
    expect(controller.videoController, isNull);
    expect(controller.hasActiveProgressTimer, isFalse);
    expect(controller.errorMessage.value, isEmpty);
  });
}

class _PendingRepository extends ShortDramaRepository {
  final started = Completer<CancelToken>();
  int resolveCount = 0;

  @override
  Future<String> resolveEpisode(
    MovieDetailEntity drama,
    int episodeIndex, {
    CancelToken? cancelToken,
  }) async {
    resolveCount++;
    started.complete(cancelToken!);
    throw await cancelToken.whenCancel;
  }
}
