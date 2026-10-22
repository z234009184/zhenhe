import 'package:zhenhe/app/design/colors/app_colors.dart';
import 'package:zhenhe/app/design/theme/theme_manager.dart';
import 'package:zhenhe/app/modules/profile/widgets/profile_hero_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Brightness originalBrightness;
  late AppThemeMode originalTheme;

  setUp(() {
    originalBrightness = ThemeManager.currentBrightness.value;
    originalTheme = ThemeManager.currentTheme.value;
  });

  tearDown(() {
    ThemeManager.currentBrightness.value = originalBrightness;
    ThemeManager.currentTheme.value = originalTheme;
  });

  testWidgets('VIP 和贡献者状态展示正确且交互只触发一次', (tester) async {
    var avatarTapCount = 0;
    var vipTapCount = 0;
    var contributorTapCount = 0;

    await _pumpHero(
      tester,
      isVip: true,
      isContributor: true,
      vipStatusText: 'VIP 会员 · 剩余 8 天',
      onAvatarTap: () => avatarTapCount += 1,
      onVipTap: () => vipTapCount += 1,
      onContributorTap: () => contributorTapCount += 1,
    );

    expect(find.text('VIP'), findsOneWidget);
    expect(find.text('VIP 会员 · 剩余 8 天'), findsOneWidget);
    expect(find.text('贡献者'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('查看头像'));
    await tester.tap(find.text('VIP 会员 · 剩余 8 天'));
    await tester.tap(find.text('贡献者'));

    expect(avatarTapCount, 1);
    expect(vipTapCount, 1);
    expect(contributorTapCount, 1);
  });

  testWidgets('非 VIP 空简介显示准确的空状态', (tester) async {
    await _pumpHero(tester, isVip: false, description: '');

    expect(find.text('暂无个人简介'), findsOneWidget);
    expect(find.text('开通 VIP 获得更省心体验'), findsOneWidget);
    expect(find.text('VIP'), findsNothing);
  });

  testWidgets('对外隐藏时非 VIP 不显示会员文案且不能进入会员中心', (tester) async {
    var vipTapCount = 0;
    await _pumpHero(
      tester,
      isVip: false,
      showVipStatus: false,
      enableVipTap: false,
      onVipTap: () => vipTapCount += 1,
    );

    expect(find.text('开通 VIP 获得更省心体验'), findsNothing);
    expect(find.byIcon(Icons.arrow_forward_ios_rounded), findsNothing);

    await tester.tap(find.text('非常非常长的用户昵称用于测试'));
    expect(vipTapCount, 0);
  });

  testWidgets('加载态不展示占位用户文案', (tester) async {
    await _pumpHero(tester, isLoading: true);

    expect(find.text('非常非常长的用户昵称用于测试'), findsNothing);
    expect(find.text('暂无个人简介'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('白天模式的用户信息和非 VIP 提示使用深色前景', (tester) async {
    await _pumpHero(tester, brightness: Brightness.light, isVip: false);

    final name = tester.widget<Text>(find.text('非常非常长的用户昵称用于测试'));
    final description = tester.widget<Text>(find.text('认真看好内容'));
    final vipPrompt = tester.widget<Text>(find.text('开通 VIP 获得更省心体验'));
    final arrow = tester.widget<Icon>(
      find.byIcon(Icons.arrow_forward_ios_rounded),
    );

    expect(name.style?.color, AppColors.textPrimary);
    expect(description.style?.color, AppColors.textSecondary);
    expect(
      vipPrompt.style?.color,
      AppColors.textPrimary.withValues(alpha: 0.82),
    );
    expect(arrow.color, AppColors.textTertiary);
  });

  testWidgets('黑夜模式保留当前的浅色用户信息前景', (tester) async {
    await _pumpHero(tester, brightness: Brightness.dark, isVip: false);

    final name = tester.widget<Text>(find.text('非常非常长的用户昵称用于测试'));
    final description = tester.widget<Text>(find.text('认真看好内容'));
    final vipPrompt = tester.widget<Text>(find.text('开通 VIP 获得更省心体验'));

    expect(name.style?.color, Colors.white);
    expect(description.style?.color, Colors.white.withValues(alpha: 0.7));
    expect(vipPrompt.style?.color, Colors.white.withValues(alpha: 0.88));
  });

  testWidgets('白天模式 VIP 状态使用深色金色文字', (tester) async {
    await _pumpHero(
      tester,
      brightness: Brightness.light,
      isVip: true,
      vipStatusText: 'VIP 会员 · 剩余 8 天',
    );

    final vipStatus = tester.widget<Text>(find.text('VIP 会员 · 剩余 8 天'));
    expect(vipStatus.style?.color, const Color(0xFF7A4600));
  });

  testWidgets('白天模式加载占位使用深色低透明度前景', (tester) async {
    await _pumpHero(tester, brightness: Brightness.light, isLoading: true);

    final avatar = tester.widget<Container>(
      find.byKey(const ValueKey('profile_hero_avatar_placeholder')),
    );
    final line = tester.widget<Container>(
      find.descendant(
        of: find.byKey(const ValueKey('profile_hero_name_placeholder')),
        matching: find.byType(Container),
      ),
    );

    expect(
      (avatar.decoration as BoxDecoration).color,
      AppColors.textPrimary.withValues(alpha: 0.1),
    );
    expect(
      (line.decoration as BoxDecoration).color,
      AppColors.textPrimary.withValues(alpha: 0.09),
    );
  });

  testWidgets('320 宽度、长文案和减少动态效果下不溢出', (tester) async {
    await _pumpHero(
      tester,
      size: const Size(320, 640),
      description: '这是一段很长很长的个人简介，用于验证窄屏显示时能够安全截断而不会发生布局溢出',
      disableAnimations: true,
      highContrast: true,
    );

    expect(find.text('非常非常长的用户昵称用于测试'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _pumpHero(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  Brightness brightness = Brightness.dark,
  bool isVip = false,
  bool isLoading = false,
  bool isContributor = false,
  String description = '认真看好内容',
  String? vipStatusText,
  bool disableAnimations = false,
  bool highContrast = false,
  bool showVipStatus = true,
  bool enableVipTap = true,
  VoidCallback? onAvatarTap,
  VoidCallback? onVipTap,
  VoidCallback? onContributorTap,
}) async {
  ThemeManager.currentTheme.value = AppThemeMode.dark;
  ThemeManager.currentBrightness.value = brightness;

  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(brightness: brightness),
      home: MediaQuery(
        data: MediaQueryData(
          size: size,
          disableAnimations: disableAnimations,
          highContrast: highContrast,
        ),
        child: Scaffold(
          body: SizedBox(
            width: size.width,
            height: 278,
            child: ProfileHeroSection(
              avatar: const ColoredBox(color: Colors.deepPurple),
              userName: '非常非常长的用户昵称用于测试',
              description: description,
              isVip: isVip,
              isLoading: isLoading,
              isContributor: isContributor,
              vipStatusText: vipStatusText,
              onAvatarTap: onAvatarTap ?? () {},
              onVipTap: onVipTap ?? () {},
              onContributorTap: onContributorTap ?? () {},
              showVipStatus: showVipStatus,
              enableVipTap: enableVipTap,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}
