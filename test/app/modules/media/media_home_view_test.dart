import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:zhenhe/app/design/components/zh_button.dart';
import 'package:zhenhe/app/design/components/zh_empty_state.dart';
import 'package:zhenhe/app/design/components/zh_segmented.dart';
import 'package:zhenhe/app/design/tokens/zh_colors.dart';
import 'package:zhenhe/app/modules/media/controllers/media_home_controller.dart';
import 'package:zhenhe/app/modules/media/views/media_home_view.dart';

/// T18 验收：文音页分段、会员规则与分段状态保留。
class _CountingPage extends StatefulWidget {
  const _CountingPage(this.label);

  final String label;

  static final Map<String, int> created = {};

  @override
  State<_CountingPage> createState() => _CountingPageState();
}

class _CountingPageState extends State<_CountingPage> {
  @override
  void initState() {
    super.initState();
    _CountingPage.created[widget.label] =
        (_CountingPage.created[widget.label] ?? 0) + 1;
  }

  @override
  Widget build(BuildContext context) =>
      Center(child: Text('${widget.label}内容'));
}

void main() {
  late int requireVipCalls;

  setUp(() {
    Get.testMode = true;
    Get.reset();
    _CountingPage.created.clear();
    requireVipCalls = 0;
  });

  tearDown(Get.reset);

  Future<MediaHomeController> pump(
    WidgetTester tester, {
    required bool isVip,
    required bool showVipEntry,
  }) async {
    final controller = MediaHomeController(
      isVip: () => isVip,
      showVipEntry: () => showVipEntry,
      onRequireVip: () => requireVipCalls++,
    );
    Get.put(controller);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: const [ZhColors.dark]),
        home: Scaffold(
          body: MediaHomeView(
            musicBuilder: (_) => const _CountingPage('音乐'),
            readingBuilder: (_) => const _CountingPage('阅读'),
          ),
        ),
      ),
    );
    await tester.pump();
    return controller;
  }

  testWidgets('VIP 显示两个分段，默认音乐', (tester) async {
    final controller = await pump(tester, isVip: true, showVipEntry: false);
    expect(controller.showMusic, isTrue);
    expect(find.byType(ZhSegmented<MediaSegment>), findsOneWidget);
    expect(find.text('音乐'), findsOneWidget);
    expect(find.text('阅读'), findsOneWidget);
    expect(controller.segment.value, MediaSegment.music);
    expect(find.text('音乐内容'), findsOneWidget);
  });

  testWidgets('切换分段后切回不重建页面', (tester) async {
    final controller = await pump(tester, isVip: true, showVipEntry: true);
    await tester.tap(find.text('阅读'));
    await tester.pump();
    expect(controller.segment.value, MediaSegment.reading);
    expect(find.text('阅读内容'), findsOneWidget);

    await tester.tap(find.text('音乐'));
    await tester.pump();
    await tester.tap(find.text('阅读'));
    await tester.pump();
    expect(_CountingPage.created['音乐'], 1);
    expect(_CountingPage.created['阅读'], 1);
  });

  testWidgets('非 VIP 但入口开放时显示会员提示并可开通', (tester) async {
    await pump(tester, isVip: false, showVipEntry: true);
    expect(find.byType(ZhSegmented<MediaSegment>), findsOneWidget);
    expect(find.byType(ZhEmptyState), findsOneWidget);
    expect(find.text('音乐为会员功能'), findsOneWidget);
    expect(find.text('音乐内容'), findsNothing);
    expect(_CountingPage.created['音乐'], isNull);

    await tester.tap(find.widgetWithText(ZhButton, '开通会员'));
    expect(requireVipCalls, 1);
  });

  testWidgets('入口未开放且非 VIP 时只显示阅读，无分段控件', (tester) async {
    final controller = await pump(tester, isVip: false, showVipEntry: false);
    expect(controller.showMusic, isFalse);
    expect(find.byType(ZhSegmented<MediaSegment>), findsNothing);
    expect(find.text('阅读内容'), findsOneWidget);
    expect(find.text('音乐为会员功能'), findsNothing);
  });

  test('select 只接受可见分段', () {
    final controller = MediaHomeController(
      isVip: () => false,
      showVipEntry: () => false,
      onRequireVip: () {},
    );
    expect(controller.segment.value, MediaSegment.reading);
    controller.select(MediaSegment.music);
    expect(controller.segment.value, MediaSegment.reading);
  });
}
