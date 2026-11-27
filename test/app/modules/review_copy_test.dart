import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:zhenhe/app/modules/about/controllers/about_controller.dart';
import 'package:zhenhe/app/modules/exception/controllers/exception_controller.dart';
import 'package:zhenhe/app/modules/privacy/controllers/privacy_controller.dart';
import 'package:zhenhe/app/services/capability/capability_service.dart';
import 'package:zhenhe/app/services/capability/review_copy.dart';
import 'package:zhenhe/app_session.dart';

/// 审核面文案：必须是播放器工具口径，不能出现影视聚合、片源、会员等表述。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory storageDirectory;

  setUpAll(() async {
    storageDirectory = await Directory.systemTemp.createTemp('review_copy_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
          return storageDirectory.path;
        });
    await GetStorage.init();
  });

  tearDownAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, null);
    await storageDirectory.delete(recursive: true);
  });

  setUp(() {
    app = AppSession();
    Get.testMode = true;
    GetStorage().erase();
  });

  tearDown(Get.reset);

  Future<void> usePreset(String preset) async {
    final capability = Get.put(
      CapabilityService(
        loader: () async => {'capability_preset': preset},
        storage: GetStorage(),
      ),
    );
    addTearDown(capability.onClose);
    await capability.refresh();
  }

  const forbidden = [
    '影视资源',
    '聚合',
    '片源',
    '直播源',
    '盗版',
    '会员',
    '充值',
    'VIP',
    '豆瓣',
    '短剧',
    '影院',
  ];

  test('审核面协议与隐私政策不含内容业务表述', () {
    for (final text in [ReviewCopy.userAgreement, ReviewCopy.privacyPolicy]) {
      for (final word in forbidden) {
        expect(text.contains(word), isFalse, reason: '$word 出现在审核文案中');
      }
    }
    expect(ReviewCopy.userAgreement, contains('播放工具'));
    expect(ReviewCopy.userAgreement, contains('不内置任何媒体资源'));
    expect(ReviewCopy.privacyPolicy, contains('隐私政策'));
    expect(ReviewCopy.privacyPolicy, contains('Supabase'));
  });

  test('审核面用户协议使用工具口径文本', () async {
    await usePreset('review');
    final controller = PrivacyController()..onInit();

    expect(controller.sections, isNotEmpty);
    final joined = controller.sections
        .map((section) => '${section.title}${section.content.join()}')
        .join();
    expect(joined, contains('视频播放工具'));
    for (final word in forbidden) {
      expect(joined.contains(word), isFalse, reason: word);
    }
  });

  test('完整面仍使用原有用户协议', () async {
    await usePreset('full');
    final controller = PrivacyController()..onInit();

    final joined = controller.sections
        .map((section) => '${section.title}${section.content.join()}')
        .join();
    expect(joined, contains('直播源'));
  });

  test('隐私政策按能力切换文本', () async {
    await usePreset('review');
    final review = ExceptionController()..onInit();
    final reviewText = review.sections
        .map((section) => '${section.title}${section.content.join()}')
        .join();
    expect(reviewText, contains('不会上传您选择播放的本地视频文件'));

    Get.reset();
    await usePreset('full');
    final full = ExceptionController()..onInit();
    final fullText = full.sections
        .map((section) => '${section.title}${section.content.join()}')
        .join();
    expect(fullText, contains('IMDb'));
  });

  test('关于页在审核面只描述播放器能力', () async {
    await usePreset('review');
    final controller = AboutController();

    final titles = controller.features.map((e) => e.title).toList();
    expect(titles, contains('本机播放'));
    expect(titles, contains('链接播放'));
    expect(titles, isNot(contains('海量资源')));
    for (final message in controller.developerMessages) {
      expect(message.contains('影视'), isFalse);
    }
    expect(controller.footerMessage, contains('App Store'));
  });

  test('关于页在完整面保留原有描述', () async {
    await usePreset('full');
    final controller = AboutController();

    expect(controller.features.map((e) => e.title), contains('海量资源'));
  });

  test('设置页对游客与审核面隐藏内部项', () {
    final source = File(
      'lib/app/modules/setting/views/setting_view.dart',
    ).readAsStringSync();

    expect(source, contains('if (app.isLogin())'));
    expect(source, contains('if (!app.isReviewSurface)'));
    expect(source, contains("app.isReviewSurface ? '播放设置' : '播放体验'"));
    expect(source, contains('if (app.isLogin())'));
  });

  test('游客「我的」提供设置入口以保证隐私政策可达', () {
    final source = File(
      'lib/app/modules/profile/views/profile_view.dart',
    ).readAsStringSync();
    final guestStart = source.indexOf(
      'List<ProfileServiceItem> _buildGuestServiceItems(',
    );
    expect(guestStart, greaterThanOrEqualTo(0));
    final guestEnd = source.indexOf(
      'List<ProfileServiceItem> _buildReviewServiceItems(',
      guestStart,
    );
    expect(guestEnd, greaterThan(guestStart));
    final guestSection = source.substring(guestStart, guestEnd);
    expect(guestSection, contains('Routes.SETTING'));
  });
}
