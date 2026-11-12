import 'package:zhenhe/app/modules/profile/widgets/profile_dashboard_sections.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('片库 Bento 展示真实计数并触发正确入口', (tester) async {
    var continueTapCount = 0;
    var favoriteTapCount = 0;
    var downloadTapCount = 0;

    await _pumpWidget(
      tester,
      child: ProfileLibraryBento(
        continueCount: 12,
        favoriteCount: 6,
        downloadCount: 3,
        activeDownloadCount: 2,
        isLoading: false,
        onContinueTap: () => continueTapCount += 1,
        onFavoriteTap: () => favoriteTapCount += 1,
        onDownloadTap: () => downloadTapCount += 1,
      ),
    );

    expect(find.text('12'), findsOneWidget);
    expect(find.text('6'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('2 个进行中'), findsOneWidget);

    await tester.tap(find.text('继续看'));
    await tester.tap(find.text('想看'));
    await tester.tap(find.text('离线'));

    expect(continueTapCount, 1);
    expect(favoriteTapCount, 1);
    expect(downloadTapCount, 1);
  });

  testWidgets('常用服务与支持入口分别触发一次', (tester) async {
    final taps = <String>[];
    await _pumpWidget(
      tester,
      child: ProfileServiceSections(
        primaryTitle: '常用服务',
        primaryItems: [
          _item('影视工具', () => taps.add('tool')),
          _item('分享好友', () => taps.add('share')),
          _item('官网地址', () => taps.add('web')),
          _item('检查更新', () => taps.add('update')),
        ],
        secondaryItems: [_item('联系开发者', () => taps.add('contact'))],
      ),
    );

    for (final title in ['影视工具', '分享好友', '官网地址', '检查更新', '联系开发者']) {
      await tester.tap(find.text(title));
    }

    expect(taps, ['tool', 'share', 'web', 'update', 'contact']);
  });

  testWidgets('常用服务网格不重复应用顶部安全区', (tester) async {
    await _pumpWidget(
      tester,
      padding: const EdgeInsets.only(top: 59),
      child: ProfileServiceSections(
        primaryTitle: '常用服务',
        primaryItems: [
          _item('影视工具', () {}),
          _item('分享好友', () {}),
          _item('官网地址', () {}),
          _item('检查更新', () {}),
        ],
      ),
    );

    final titleRect = tester.getRect(find.text('常用服务'));
    final firstTileRect = tester.getRect(
      find.ancestor(of: find.text('影视工具'), matching: find.byType(InkWell)),
    );

    expect(firstTileRect.top - titleRect.bottom, lessThan(24));
  });

  testWidgets('审核态样式不展示支持分组', (tester) async {
    await _pumpWidget(
      tester,
      child: ProfileServiceSections(
        primaryTitle: '账户服务',
        primaryItems: [
          _item('个人资料', () {}),
          _item('扫描二维码', () {}),
          _item('退出登录', () {}),
        ],
      ),
    );

    expect(find.text('账户服务'), findsOneWidget);
    expect(find.text('支持与关于'), findsNothing);
    expect(find.text('退出登录'), findsOneWidget);
  });

  testWidgets('320 宽度、高对比度和减少动态效果下不溢出', (tester) async {
    await _pumpWidget(
      tester,
      size: const Size(320, 700),
      highContrast: true,
      disableAnimations: true,
      child: ProfileLibraryBento(
        continueCount: 999999,
        favoriteCount: 888888,
        downloadCount: 777777,
        activeDownloadCount: 666666,
        isLoading: true,
        onContinueTap: () {},
        onFavoriteTap: () {},
        onDownloadTap: () {},
      ),
    );

    expect(find.text('我的片库'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('840 宽度浅色模式下服务布局不溢出', (tester) async {
    await _pumpWidget(
      tester,
      size: const Size(840, 900),
      brightness: Brightness.light,
      child: ProfileServiceSections(
        primaryTitle: '常用服务',
        primaryItems: [
          _item('影视工具', () {}),
          _item('分享好友', () {}),
          _item('官网地址', () {}),
          _item('检查更新', () {}),
        ],
      ),
    );

    expect(find.text('常用服务'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('320 宽度双倍字号下片库计数与服务入口均可读可点', (tester) async {
    var downloads = 0;
    var shares = 0;
    await _pumpWidget(
      tester,
      size: const Size(320, 900),
      textScale: 2,
      disableAnimations: true,
      child: Column(
        children: [
          ProfileLibraryBento(
            continueCount: 12,
            favoriteCount: 6,
            downloadCount: 3,
            activeDownloadCount: 2,
            isLoading: false,
            onContinueTap: () {},
            onFavoriteTap: () {},
            onDownloadTap: () => downloads++,
          ),
          ProfileServiceSections(
            primaryTitle: '常用服务',
            primaryItems: [_item('分享好友', () => shares++)],
          ),
        ],
      ),
    );

    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('离线'));
    await tester.tap(find.text('离线'));
    await tester.ensureVisible(find.text('分享好友'));
    await tester.tap(find.text('分享好友'));
    expect(downloads, 1);
    expect(shares, 1);
  });
}

ProfileServiceItem _item(String title, VoidCallback onTap) {
  return ProfileServiceItem(
    icon: Icons.star_rounded,
    title: title,
    subtitle: '用于测试的服务说明',
    color: Colors.deepPurple,
    onTap: onTap,
  );
}

Future<void> _pumpWidget(
  WidgetTester tester, {
  required Widget child,
  Size size = const Size(390, 844),
  Brightness brightness = Brightness.dark,
  bool highContrast = false,
  bool disableAnimations = false,
  EdgeInsets padding = EdgeInsets.zero,
  double textScale = 1,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(brightness: brightness),
      home: MediaQuery(
        data: MediaQueryData(
          size: size,
          padding: padding,
          highContrast: highContrast,
          disableAnimations: disableAnimations,
          textScaler: TextScaler.linear(textScale),
        ),
        child: Scaffold(
          body: SingleChildScrollView(
            child: SizedBox(width: size.width, child: child),
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 700));
}
