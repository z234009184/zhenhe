import 'package:zhenhe/app/data/movie_detail_entity.dart';
import 'package:zhenhe/app/modules/analytics/controllers/analytics_controller.dart';
import 'package:zhenhe/app/modules/analytics/views/analytics_view.dart';
import 'package:zhenhe/app/services/history_service.dart';
import 'package:zhenhe/app/services/watch_analytics_service.dart';
import 'package:zhenhe/app/design/theme/theme_manager.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Brightness originalBrightness;

  setUp(() {
    Get.testMode = true;
    originalBrightness = ThemeManager.currentBrightness.value;
  });

  tearDown(() {
    ThemeManager.currentBrightness.value = originalBrightness;
    Get.reset();
  });

  testWidgets('窄屏使用 2×2 指标并可从类型下钻作品', (tester) async {
    final controller = await _registerController([
      _record(
        id: 1,
        name: '窄屏测试电影',
        watchedAt: DateTime.now(),
        typeName: '动作电影',
        actors: '很长很长的演员姓名用于测试省略显示',
      ),
    ]);

    await _pumpView(tester, const Size(390, 844), controller);

    expect(find.byKey(const Key('analytics-metric-grid-2')), findsOneWidget);
    expect(
      find.byKey(const Key('analytics-preference-narrow')),
      findsOneWidget,
    );
    expect(find.text('窄屏测试电影'), findsNothing);
    expect(tester.takeException(), isNull);

    final movieType = find.byKey(const Key('analytics-type-movie'));
    await tester.ensureVisible(movieType);
    await tester.pumpAndSettle();
    await tester.tap(movieType);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byKey(const Key('analytics-record-list')), findsOneWidget);
    expect(find.text('窄屏测试电影'), findsOneWidget);
    expect(controller.analytics.value?.totalRecords, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('宽屏使用四列指标和双列偏好布局', (tester) async {
    final controller = await _registerController([
      _record(
        id: 1,
        name: '宽屏测试',
        watchedAt: DateTime.now(),
        typeName: '电视剧',
        actors: '演员甲',
      ),
    ]);

    await _pumpView(tester, const Size(1280, 900), controller);

    expect(find.byKey(const Key('analytics-metric-grid-4')), findsOneWidget);
    expect(find.byKey(const Key('analytics-preference-wide')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('周期无数据时保留周期选择并可查看全部', (tester) async {
    final oldRecord = _record(
      id: 1,
      name: '旧记录',
      watchedAt: DateTime(2020, 1, 1),
      typeName: '电影',
    );
    final controller = await _registerController([oldRecord]);

    await _pumpView(tester, const Size(390, 844), controller);

    expect(find.byKey(const Key('analytics-period-selector')), findsOneWidget);
    expect(find.byKey(const Key('analytics-empty-period')), findsOneWidget);
    await tester.tap(find.text('查看全部'));
    await tester.pumpAndSettle();

    expect(controller.selectedPeriod.value.name, 'all');
    expect(find.text('旧记录'), findsNothing);
    expect(find.byKey(const Key('analytics-metric-grid-2')), findsOneWidget);
  });

  for (final brightness in [Brightness.light, Brightness.dark]) {
    testWidgets('${brightness.name} 模式完全空态无溢出', (tester) async {
      ThemeManager.currentBrightness.value = brightness;
      final controller = await _registerController([]);

      await _pumpView(tester, const Size(360, 720), controller);

      expect(find.byKey(const Key('analytics-empty-all')), findsOneWidget);
      expect(find.text('还没有观看记录'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}

Future<AnalyticsController> _registerController(
  List<MovieDetailEntity> records,
) async {
  final controller = AnalyticsController(
    analyticsService: WatchAnalyticsService(),
    historyService: _WidgetHistoryService(records),
    isLoggedIn: () => false,
    requiresPrivacyUnlock: () => false,
    requestPrivacyUnlock: () async => true,
    closePage: () {},
    navigate: (route, {arguments}) async => null,
    accessAlreadyGranted: true,
  );
  await controller.initialize();
  return controller;
}

Future<void> _pumpView(
  WidgetTester tester,
  Size size,
  AnalyticsController controller,
) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    GetMaterialApp(
      theme: ThemeData(brightness: ThemeManager.currentBrightness.value),
      home: AnalyticsView(controllerOverride: controller),
    ),
  );
  await tester.pumpAndSettle();
}

MovieDetailEntity _record({
  required int id,
  required String name,
  required DateTime watchedAt,
  String? typeName,
  String? actors,
}) {
  return MovieDetailEntity()
    ..vodId = id
    ..vodName = name
    ..historyTime = watchedAt.millisecondsSinceEpoch
    ..historyPosition = 30
    ..historyDuration = 100
    ..typeName = typeName
    ..vodActor = actors;
}

class _WidgetHistoryService extends HistoryService {
  _WidgetHistoryService(this.records);

  final List<MovieDetailEntity> records;

  @override
  List<MovieDetailEntity> getHistoryList() => List.of(records);

  @override
  String buildContentKey(MovieDetailEntity entity) => entity.vodName!;

  @override
  bool isHistoryCompleted(MovieDetailEntity entity) =>
      entity.historyDuration > 0 &&
      entity.historyPosition / entity.historyDuration >= 0.95;
}
