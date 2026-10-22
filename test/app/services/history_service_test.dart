import 'dart:io';

import 'package:zhenhe/app/data/movie_detail_entity.dart';
import 'package:zhenhe/app/services/history_service.dart';
import 'package:zhenhe/app/utils/app_constants.dart';
import 'package:zhenhe/app_session.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_storage/get_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
  const sharedPreferencesChannel = MethodChannel(
    'plugins.flutter.io/shared_preferences',
  );
  final tempDir = Directory.systemTemp.createTempSync('zhenhe_history_test');

  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
          return tempDir.path;
        });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(sharedPreferencesChannel, (call) async {
          switch (call.method) {
            case 'getAll':
            case 'getAllWithParameters':
              return <String, Object>{};
            case 'setString':
            case 'setBool':
            case 'setInt':
            case 'setDouble':
            case 'remove':
            case 'clear':
            case 'clearWithParameters':
              return true;
          }
          return null;
        });
    await GetStorage.init();
    await Supabase.initialize(
      url: AppConstants.supabaseUrl,
      // ignore: deprecated_member_use
      anonKey: AppConstants.supabaseAnonKey,
      debug: false,
    );
  });

  tearDownAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(sharedPreferencesChannel, null);
    tempDir.deleteSync(recursive: true);
  });

  group('HistoryService progress helpers', () {
    final service = HistoryService();

    test('clamps history episode index to available episodes', () {
      final entity = MovieDetailEntity()
        ..vodPlayUrl = '第1集\$url-1#第2集\$url-2'
        ..historyPlayIndex = 9;

      expect(service.resolveHistoryEpisodeIndex(entity), 1);
      expect(service.formatHistoryEpisodeLabel(entity), '第2集');
    });

    test('formats short drama episode label from safe index', () {
      final entity = MovieDetailEntity()
        ..isShortDrama = true
        ..vodPlayUrl = '1\$url-1#2\$url-2#3\$url-3'
        ..historyPlayIndex = 1;

      expect(service.formatHistoryEpisodeLabel(entity), '第 2 集');
    });

    test('calculates progress percent and remaining time', () {
      final entity = MovieDetailEntity()
        ..historyPosition = 600
        ..historyDuration = 1800;

      expect(
        service.calculateWatchProgressPercent(entity),
        closeTo(33.33, 0.1),
      );
      expect(service.formatRemainingWatchTime(entity), '剩余 20 分钟');
      expect(service.formatHistoryProgressSummary(entity), '已看 34%，剩余 20 分钟');
    });

    test('clamps overflowing progress percent', () {
      final entity = MovieDetailEntity()
        ..historyPosition = 1900
        ..historyDuration = 1800;

      expect(service.calculateWatchProgressPercent(entity), 100);
      expect(service.formatRemainingWatchTime(entity), '');
      expect(service.formatHistoryProgressSummary(entity), '已看 100%');
    });

    test('detects completed and unfinished history records', () {
      final unfinished = MovieDetailEntity()
        ..historyPosition = 600
        ..historyDuration = 1800;
      final completed = MovieDetailEntity()
        ..historyPosition = 1710
        ..historyDuration = 1800;

      expect(service.isHistoryCompleted(unfinished), isFalse);
      expect(service.isHistoryCompleted(completed), isTrue);
      expect(service.countUnfinishedHistory([unfinished, completed]), 1);
    });

    test('keeps short drama records in history list', () async {
      app = AppSession();
      app.storage = GetStorage();
      app.supabase = Supabase.instance;
      app.isOpenHistory.value = true;
      await app.storage.erase();

      final entity = MovieDetailEntity()
        ..vodId = 101
        ..vodName = '测试短剧'
        ..vodPlayUrl = '第1集\$url-1#第2集\$url-2'
        ..sourceName = '短剧源'
        ..sourceUrl = 'https://short.example/api.php'
        ..isShortDrama = true
        ..shortDramaSourceCode = 'short-primary'
        ..historyTime = 123456789
        ..historyPlayIndex = 1
        ..historyPosition = 65
        ..historyDuration = 120;

      service.saveHistory(entity);

      final history = service.getHistoryList();
      expect(history, hasLength(1));
      expect(history.single.isShortDrama, isTrue);
      expect(history.single.shortDramaSourceCode, 'short-primary');
      expect(history.single.sourceUrl, isEmpty);
      expect(history.single.jxUrl, isEmpty);
      expect(history.single.historyPlayIndex, 1);
      expect(service.formatHistoryEpisodeLabel(history.single), '第 2 集');
    });
  });
}
