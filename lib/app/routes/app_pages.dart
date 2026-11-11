import '../modules/invite/bindings/invite_binding.dart';
import '../modules/invite/views/invite_view.dart';
import '../modules/reading/bindings/reading_binding.dart';
import '../modules/reading/views/reading_pages.dart';
import '../modules/reading/views/reading_reader_view.dart';
import '../modules/reading/views/reading_site_login_view.dart';
import '../modules/reading/views/comic_pages.dart';
import 'package:get/get.dart';
import '../modules/shortplay/bindings/shortplay_player_binding.dart';
import '../modules/shortplay/views/shortplay_player_view.dart';
import '../modules/shortplay/bindings/shortplay_search_binding.dart';
import '../modules/shortplay/bindings/shortplay_history_binding.dart';
import '../modules/shortplay/views/shortplay_search_view.dart';
import '../modules/shortplay/views/shortplay_history_view.dart';
import '../modules/shortplay/bindings/shortplay_cache_binding.dart';
import '../modules/shortplay/views/shortplay_cache_view.dart';
import '../modules/shortplay/bindings/shortplay_share_binding.dart';
import '../modules/shortplay/views/shortplay_share_view.dart';

import '../modules/about/bindings/about_binding.dart';
import '../modules/about/views/about_view.dart';
import '../modules/coin_ledger/bindings/coin_ledger_binding.dart';
import '../modules/coin_ledger/views/coin_ledger_view.dart';
import '../modules/vip/bindings/vip_binding.dart';
import '../modules/vip/views/vip_view.dart';
import '../modules/vip_admin/bindings/vip_admin_binding.dart';
import '../modules/vip_admin/views/coin_admin_ledger_view.dart';
import '../modules/vip_admin/views/vip_admin_settings_view.dart';
import '../modules/vip_admin/views/vip_admin_view.dart';
import '../modules/data_center/bindings/data_center_binding.dart';
import '../modules/data_center/views/data_center_view.dart';
import '../modules/device_support/bindings/device_support_binding.dart';
import '../modules/device_support/views/device_support_view.dart';
import '../modules/download_page/bindings/download_page_binding.dart';
import '../modules/download_page/views/download_page_view.dart';
import '../modules/exception/bindings/exception_binding.dart';
import '../modules/exception/views/exception_view.dart';
import '../modules/favorite/bindings/favorite_binding.dart';
import '../modules/favorite/views/favorite_view.dart';
import '../modules/history/bindings/history_binding.dart';
import '../modules/history/views/history_view.dart';
import '../modules/home/bindings/home_binding.dart';
import '../modules/home/views/home_view.dart';
import '../modules/home_more/bindings/home_more_binding.dart';
import '../modules/home_more/views/home_more_view.dart';
import '../modules/home_sift/bindings/home_sift_binding.dart';
import '../modules/home_sift/views/home_sift_view.dart';
import '../modules/live/bindings/live_binding.dart';
import '../modules/live/views/live_view.dart';
import '../modules/auth/bindings/auth_binding.dart';
import '../modules/auth/views/login_page.dart';
import '../modules/auth/views/register_page.dart';
import '../modules/auth/views/forgot_password_page.dart';
import '../modules/message/bindings/message_binding.dart';
import '../modules/message/views/message_view.dart';
import '../modules/privacy/bindings/privacy_binding.dart';
import '../modules/privacy/views/privacy_view.dart';
import '../modules/privacy_security/bindings/privacy_security_binding.dart';
import '../modules/privacy_security/views/privacy_security_view.dart';
import '../modules/app_lock/bindings/app_lock_binding.dart';
import '../modules/app_lock/views/app_lock_view.dart';
import '../modules/analytics/bindings/analytics_binding.dart';
import '../modules/analytics/views/analytics_view.dart';
import '../modules/profile/bindings/profile_binding.dart';
import '../modules/profile/views/profile_view.dart';
import '../modules/qrcode/bindings/qrcode_binding.dart';
import '../modules/qrcode/views/qrcode_view.dart';
import '../modules/root/bindings/root_shell_binding.dart';
import '../modules/root/views/root_view.dart';
import '../modules/search/bindings/search_binding.dart';
import '../modules/search/views/search_view.dart';
import '../modules/setting/bindings/setting_binding.dart';
import '../modules/setting/views/setting_view.dart';
import '../modules/short_video/bindings/short_video_binding.dart';
import '../modules/short_video/views/short_video_view.dart';
import '../modules/time/bindings/time_binding.dart';
import '../modules/time/views/fliqio_clock_view.dart';
import '../modules/tool/bindings/tool_binding.dart';
import '../modules/unit_converter/bindings/unit_converter_binding.dart';
import '../modules/unit_converter/views/unit_converter_view.dart';
import '../modules/timer/bindings/timer_binding.dart';
import '../modules/timer/views/timer_view.dart';
import '../modules/danmaku/bindings/danmaku_binding.dart';
import '../modules/danmaku/views/danmaku_view.dart';
import '../modules/tool/views/tool_view.dart';
import '../modules/video_detail/bindings/video_detail_binding.dart';
import '../modules/video_detail/views/video_detail_view.dart';
import '../modules/webpage/bindings/webpage_binding.dart';
import '../modules/webpage/views/webpage_view.dart';
import '../modules/super_webview/bindings/super_webview_binding.dart';
import '../modules/super_webview/views/super_webview_view.dart';
import '../modules/celebrity_detail/bindings/celebrity_detail_binding.dart';
import '../modules/celebrity_detail/views/celebrity_detail_view.dart';
import '../modules/short_video/bindings/short_drama_episode_binding.dart';
import '../modules/short_video/views/short_drama_episode_view.dart';
import '../modules/account_security/bindings/account_security_binding.dart';
import '../modules/local_player/bindings/local_player_binding.dart';
import '../modules/local_player/views/local_player_view.dart';
import '../services/capability/capability_route_guard.dart';
import '../modules/account_security/views/account_security_view.dart';

part 'app_routes.dart';

class AppPages {
  AppPages._();

  static const INITIAL = Routes.ROOT;

  /// 对外路由表：统一注入能力门禁，关闭的能力无法通过任何入口进入。
  static final List<GetPage> routes = [
    for (final page in _declaredRoutes)
      page.copy(
        middlewares: [
          ...?page.middlewares,
          CapabilityRouteMiddleware(redirectTo: Routes.ROOT),
        ],
      ),
  ];

  static final List<GetPage> _declaredRoutes = [
    GetPage(
      name: _Paths.READING,
      page: () => const ReadingHomeView(),
      binding: ReadingBinding(page: 'home'),
      middlewares: [ReadingAuthGuard()],
    ),
    GetPage(
      name: _Paths.READING_SEARCH,
      page: () => const ReadingSearchView(),
      binding: ReadingBinding(page: 'search'),
      middlewares: [ReadingAuthGuard()],
    ),
    GetPage(
      name: _Paths.READING_DETAIL,
      page: () => const ReadingDetailView(),
      binding: ReadingBinding(page: 'detail'),
      middlewares: [ReadingAuthGuard()],
    ),
    GetPage(
      name: _Paths.READING_READER,
      page: () => const ReadingReaderView(),
      binding: ReadingBinding(page: 'reader'),
      middlewares: [ReadingAuthGuard()],
    ),
    GetPage(
      name: _Paths.READING_SOURCES,
      page: () => const ReadingSourcesView(),
      binding: ReadingBinding(page: 'sources'),
      middlewares: [ReadingAuthGuard()],
    ),
    GetPage(
      name: _Paths.READING_SITE_LOGIN,
      page: () => const ReadingSiteLoginView(),
      binding: ReadingBinding(page: 'siteLogin'),
      middlewares: [ReadingAuthGuard()],
    ),
    GetPage(
      name: _Paths.READING_DOWNLOADS,
      page: () => const ReadingDownloadsView(),
      binding: ReadingBinding(page: 'downloads'),
      middlewares: [ReadingAuthGuard()],
    ),
    GetPage(
      name: _Paths.READING_COMICS,
      page: () => const ComicHomeView(),
      binding: ReadingBinding(page: 'comics'),
      middlewares: [ReadingAuthGuard()],
    ),
    GetPage(
      name: _Paths.READING_COMIC_SEARCH,
      page: () => const ComicSearchView(),
      binding: ReadingBinding(page: 'comicSearch'),
      middlewares: [ReadingAuthGuard()],
    ),
    GetPage(
      name: _Paths.READING_COMIC_DETAIL,
      page: () => const ComicDetailView(),
      binding: ReadingBinding(page: 'comicDetail'),
      middlewares: [ReadingAuthGuard()],
    ),
    GetPage(
      name: _Paths.READING_COMIC_READER,
      page: () => const ComicReaderView(),
      binding: ReadingBinding(page: 'comicReader'),
      middlewares: [ReadingAuthGuard()],
    ),

    GetPage(
      name: _Paths.LOGIN,
      page: () => const LoginPage(),
      binding: AuthBinding(),
      transition: Transition.fadeIn,
      popGesture: false,
    ),
    GetPage(
      name: '/auth/register',
      page: () => const RegisterPage(),
      binding: AuthBinding(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: '/auth/forgot-password',
      page: () => const ForgotPasswordPage(),
      binding: AuthBinding(),
      transition: Transition.rightToLeft,
    ),
    GetPage(name: _Paths.HOME, page: () => HomeView(), binding: HomeBinding()),
    GetPage(
      name: _Paths.HOME_MORE,
      page: () => HomeMoreView(),
      binding: HomeMoreBinding(),
    ),
    GetPage(
      name: _Paths.HOME_SIFT,
      page: () => HomeSiftView(),
      binding: HomeSiftBinding(),
    ),
    GetPage(
      name: _Paths.SEARCH,
      page: () => SearchView(),
      binding: SearchBinding(),
    ),
    GetPage(
      name: _Paths.VIDEO_DETAIL,
      page: () => const VideoDetailView(),
      binding: VideoDetailBinding(),
    ),
    GetPage(
      name: _Paths.PROFILE,
      page: () => const ProfileView(),
      binding: ProfileBinding(),
      transition: Transition.cupertino,
    ),
    GetPage(
      name: _Paths.DEVICE_SUPPORT,
      page: () => const DeviceSupportView(),
      binding: DeviceSupportBinding(),
    ),
    GetPage(
      name: _Paths.PRIVACY,
      page: () => const PrivacyView(),
      binding: PrivacyBinding(),
    ),
    GetPage(
      name: _Paths.ABOUT,
      page: () => const AboutView(),
      binding: AboutBinding(),
    ),
    GetPage(
      name: _Paths.EXCEPTION,
      page: () => const ExceptionView(),
      binding: ExceptionBinding(),
    ),
    GetPage(
      name: _Paths.ROOT,
      page: () => RootView(),
      binding: RootShellBinding(),
      transition: Transition.fade,
    ),
    GetPage(
      name: _Paths.TOOL,
      page: () => const ToolView(),
      binding: ToolBinding(),
    ),
    GetPage(
      name: _Paths.MESSAGE,
      page: () => const MessageView(),
      binding: MessageBinding(),
    ),
    GetPage(
      name: _Paths.WEBPAGE,
      page: () => const WebpageView(),
      binding: WebpageBinding(),
      opaque: false,
      transition: Transition.cupertino,
    ),
    GetPage(
      name: _Paths.TIME,
      page: () => const FliqioClockView(),
      binding: TimeBinding(),
      children: [
        GetPage(
          name: _Paths.TIME,
          page: () => const FliqioClockView(),
          binding: TimeBinding(),
        ),
      ],
    ),
    GetPage(
      name: _Paths.QRCODE,
      page: () => const QrcodeView(),
      binding: QrcodeBinding(),
    ),
    GetPage(
      name: _Paths.LIVE,
      page: () => const LiveView(presentation: LiveViewPresentation.standalone),
      binding: LiveBinding(),
    ),
    GetPage(
      name: _Paths.SETTING,
      page: () => const SettingView(),
      binding: SettingBinding(),
    ),
    GetPage(
      name: _Paths.HISTORY,
      page: () => const HistoryView(),
      binding: HistoryBinding(),
    ),
    GetPage(
      name: _Paths.SHORTPLAY_PLAYER,
      page: () => const ShortplayPlayerView(),
      binding: ShortplayPlayerBinding(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: _Paths.SHORTPLAY_SEARCH,
      page: () => const ShortplaySearchView(),
      binding: ShortplaySearchBinding(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: _Paths.SHORTPLAY_SHARE,
      page: () => const ShortplayShareView(),
      binding: ShortplayShareBinding(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: _Paths.SHORTPLAY_HISTORY,
      page: () => const ShortplayHistoryView(),
      binding: ShortplayHistoryBinding(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: _Paths.SHORTPLAY_CACHE,
      page: () => const ShortplayCacheView(),
      binding: ShortplayCacheBinding(),
      transition: Transition.rightToLeft,
    ),
    GetPage(
      name: _Paths.SHORT_VIDEO,
      page: () => const ShortVideoView(),
      binding: ShortVideoBinding(),
    ),
    GetPage(
      name: _Paths.DATA_CENTER,
      page: () => const DataCenterView(),
      binding: DataCenterBinding(),
    ),
    GetPage(
      name: _Paths.DOWNLOAD_PAGE,
      page: () => const DownloadPageView(),
      binding: DownloadPageBinding(),
    ),
    GetPage(
      name: _Paths.FAVORITE,
      page: () => const FavoriteView(),
      binding: FavoriteBinding(),
    ),
    GetPage(
      name: _Paths.INVITE,
      page: () => const InviteView(),
      binding: InviteBinding(),
    ),
    GetPage(
      name: _Paths.COIN_LEDGER,
      page: () => const CoinLedgerView(),
      binding: CoinLedgerBinding(),
    ),
    GetPage(
      name: _Paths.VIP,
      page: () => const VipView(),
      binding: VipBinding(),
    ),
    GetPage(
      name: _Paths.VIP_ADMIN,
      page: () => const VipAdminView(),
      binding: VipAdminBinding(),
      transition: Transition.cupertino,
    ),
    GetPage(
      name: _Paths.VIP_ADMIN_HISTORY,
      page: () => const CoinAdminLedgerView(),
      binding: VipAdminBinding(),
      transition: Transition.cupertino,
    ),
    GetPage(
      name: _Paths.VIP_ADMIN_SETTINGS,
      page: () => const VipAdminSettingsView(),
      binding: VipAdminBinding(),
      transition: Transition.cupertino,
    ),
    GetPage(
      name: _Paths.UNIT_CONVERTER,
      page: () => const UnitConverterView(),
      binding: UnitConverterBinding(),
    ),
    GetPage(
      name: _Paths.TIMER,
      page: () => const TimerView(),
      binding: TimerBinding(),
    ),
    GetPage(
      name: _Paths.DANMAKU,
      page: () => const DanmakuView(),
      binding: DanmakuBinding(),
    ),
    GetPage(
      name: _Paths.SUPER_WEBVIEW,
      page: () => const SuperWebviewView(),
      binding: SuperWebviewBinding(),
      transition: Transition.cupertino,
    ),
    GetPage(
      name: _Paths.CELEBRITY_DETAIL,
      page: () => const CelebrityDetailView(),
      binding: CelebrityDetailBinding(),
      transition: Transition.cupertino,
    ),
    GetPage(
      name: _Paths.PRIVACY_SECURITY,
      page: () => const PrivacySecurityView(),
      binding: PrivacySecurityBinding(),
      transition: Transition.cupertino,
    ),
    GetPage(
      name: _Paths.APP_LOCK,
      page: () => const AppLockView(),
      binding: AppLockBinding(),
      transition: Transition.fadeIn,
    ),
    GetPage(
      name: _Paths.ANALYTICS,
      page: () => const AnalyticsView(),
      binding: AnalyticsBinding(),
      transition: Transition.cupertino,
    ),
    GetPage(
      name: _Paths.SHORT_DRAMA_EPISODE,
      page: () => const ShortDramaEpisodeView(),
      binding: ShortDramaEpisodeBinding(),
      transition: Transition.cupertino,
    ),
    GetPage(
      name: _Paths.ACCOUNT_SECURITY,
      page: () => const AccountSecurityView(),
      binding: AccountSecurityBinding(),
      transition: Transition.cupertino,
    ),
    GetPage(
      name: _Paths.LOCAL_PLAYER,
      page: () => const LocalPlayerView(),
      binding: LocalPlayerBinding(),
      transition: Transition.cupertino,
    ),
  ];
}
