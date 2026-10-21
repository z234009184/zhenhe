import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:get/get.dart';

import '../../../data/reading/reading_source.dart';
import '../controllers/reading_session.dart';
import 'reading_style.dart';
import 'reading_widgets.dart';

class ReadingSiteLoginView extends StatefulWidget {
  const ReadingSiteLoginView({super.key});

  @override
  State<ReadingSiteLoginView> createState() => _ReadingSiteLoginViewState();
}

class _ReadingSiteLoginViewState extends State<ReadingSiteLoginView> {
  late final ReadingSession session = Get.find<ReadingSession>();
  ReadingSource? source;
  InAppWebViewController? webView;
  String error = '';
  bool saving = false;
  bool prepared = false;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  Future<void> _prepare() async {
    await session.ready;
    if (!mounted || !session.active) return;
    if (!session.cookieBridge.supported) {
      setState(() {
        prepared = true;
        error = '当前平台暂不支持站点网页登录';
      });
      return;
    }
    final id = Get.arguments;
    final candidate = id is String ? session.source(id) : null;
    setState(() {
      source = candidate?.loginUrl == null ? null : candidate;
      prepared = true;
    });
  }

  bool _allowed(String? value) {
    final uri = Uri.tryParse(value ?? '');
    return uri != null &&
        uri.scheme == 'https' &&
        source?.allowsAuthHost(uri.host) == true;
  }

  Future<void> _finish() async {
    final current = source;
    if (current == null || saving) return;
    setState(() => saving = true);
    try {
      final count = await session.captureSiteLogin(current);
      if (!mounted || !session.active) return;
      if (count == 0) {
        setState(() => error = '没有读取到此站点的 Cookie，请确认已完成登录');
        return;
      }
      Get.back(result: true);
    } catch (e) {
      if (mounted) setState(() => error = ReadingSession.message(e));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = source;
    final colors = ReadingColors.of(context);
    return ReadingShell(
      title: current == null ? '站点登录' : '登录 ${current.name}',
      bookStyle: true,
      trailingAction: AdaptiveAppBarAction(
        iosSymbol: 'checkmark',
        icon: Icons.check_rounded,
        label: saving ? '正在保存会话' : '完成登录',
        onPressed: _finish,
      ),
      child: current == null
          ? prepared
                ? ReadingNotice(error.isEmpty ? '此书源没有可用的站点登录地址' : error)
                : const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
                  child: Text(
                    error.isNotEmpty
                        ? error
                        : '请在站点页面完成登录，然后点击右上角“完成登录”。登录状态保存在本设备。',
                    style: TextStyle(
                      fontSize: 13,
                      color: error.isEmpty
                          ? colors.secondary
                          : Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
                Expanded(
                  child: InAppWebView(
                    initialUrlRequest: URLRequest(
                      url: WebUri(current.loginUrl!),
                    ),
                    initialSettings: InAppWebViewSettings(
                      javaScriptEnabled: true,
                      useShouldOverrideUrlLoading: true,
                      javaScriptCanOpenWindowsAutomatically: true,
                      supportMultipleWindows: true,
                      mediaPlaybackRequiresUserGesture: true,
                    ),
                    onWebViewCreated: (controller) => webView = controller,
                    shouldOverrideUrlLoading: (_, action) async =>
                        action.isForMainFrame == false ||
                            _allowed(action.request.url?.toString())
                        ? NavigationActionPolicy.ALLOW
                        : NavigationActionPolicy.CANCEL,
                    onCreateWindow: (controller, action) async {
                      final url = action.request.url;
                      if (!_allowed(url?.toString()) || url == null) {
                        return false;
                      }
                      await controller.loadUrl(
                        urlRequest: URLRequest(url: url),
                      );
                      return true;
                    },
                    onReceivedError: (_, request, webError) {
                      if (request.isForMainFrame != false && mounted) {
                        setState(() => error = '站点页面加载失败，请检查网络后重试');
                      }
                    },
                    onLoadStop: (_, __) {
                      if (mounted && error.isNotEmpty) {
                        setState(() => error = '');
                      }
                    },
                  ),
                ),
              ],
            ),
    );
  }
}
