import '../../../services/shortplay/shortplay_platform_policy.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import '../../../data/shortplay/shortplay_models.dart';
import '../../../data/shortplay/shortplay_playback_record.dart';
import '../../../services/shortplay/shortplay_api.dart';
import '../../../services/shortplay/shortplay_api_factory.dart';

/// 识别页只拥有临时输入和请求，播放资源始终由播放路由管理。
class ShortplayShareController extends GetxController
    with WidgetsBindingObserver {
  ShortplayShareController({
    ShortplayShareApi? api,
    Future<String?> Function()? readClipboard,
  }) : _api = api,
       _readClipboard = readClipboard ?? _readSystemClipboard;

  ShortplayShareApi? _api;
  final Future<String?> Function() _readClipboard;
  final input = TextEditingController();
  bool busy = false, reading = false;
  String error = '';
  bool _closed = false, _started = false, _foreground = true;
  int _generation = 0;
  CancelToken? _cancel;
  bool Function()? _isCurrent;
  Future<void> Function(ShortplayPlayerRequest)? _openPlayer;

  static Future<String?> _readSystemClipboard() async =>
      (await Clipboard.getData(Clipboard.kTextPlain))?.text;

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
  }

  bool get _allowed => !_closed && _foreground && (_isCurrent?.call() ?? false);
  bool _current(int generation) => _allowed && generation == _generation;

  Future<void> start({
    required bool Function() isCurrent,
    required Future<void> Function(ShortplayPlayerRequest) openPlayer,
  }) async {
    if (_closed || _started) return;
    _isCurrent = isCurrent;
    _openPlayer = openPlayer;
    _started = true;
    await pasteAndRecognize();
  }

  Future<void> pasteAndRecognize() => _recognize(paste: true);
  Future<void> recognize() => _recognize(paste: false);

  void clear() {
    if (_closed || busy) return;
    input.clear();
    error = '';
    update();
  }

  Future<void> _recognize({required bool paste}) async {
    if (busy || !_allowed) return;
    final generation = ++_generation;
    final cancel = _cancel = CancelToken();
    busy = true;
    reading = paste;
    error = '';
    update();
    try {
      if (paste) {
        final text = await _readClipboard();
        if (!_current(generation)) return;
        if (text == null || text.trim().isEmpty) {
          error = '剪贴板暂无文字，请先复制分享内容';
          return;
        }
        input.value = TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: text.length),
        );
      }
      final text = input.text.trim();
      if (text.isEmpty) {
        error = '请先输入分享链接或口令';
        return;
      }
      if (_api == null && !ShortplayPlatformPolicy.isEnabled()) {
        error = '当前平台暂不支持短剧分享识别';
        return;
      }
      reading = false;
      update();
      final api = _api ??= createShortplayApi();
      final info = await api.fetchShareInfo(text, cancelToken: cancel);
      if (!_current(generation)) return;
      if (!RegExp(r'^[0-9]+$').hasMatch(info.videoId) ||
          (BigInt.tryParse(info.videoId) ?? BigInt.zero) <= BigInt.zero) {
        throw const ShortplayApiException('未识别到有效短剧，请检查分享内容后重试');
      }
      final serverTitle = info.title?.trim() ?? '';
      final localTitle =
          RegExp(r'《([^》]+)》').firstMatch(text)?.group(1)?.trim() ?? '';
      final series = ShortplaySeries(
        id: info.videoId,
        title: serverTitle.isNotEmpty
            ? serverTitle
            : localTitle.isNotEmpty
            ? localTitle
            : '分享短剧',
      );
      await _openPlayer?.call(
        ShortplayPlayerRequest(
          series: series,
          episodeIndex: 0,
          initialPositionMs: 0,
        ),
      );
    } catch (failure) {
      if (_current(generation) && !cancel.isCancelled) {
        error = reading
            ? '无法读取剪贴板，请长按输入框粘贴'
            : failure is ShortplayApiException
            ? failure.message
            : '识别失败，请检查网络后重试';
      }
    } finally {
      if (!_closed && generation == _generation) {
        busy = false;
        reading = false;
        _cancel = null;
        update();
      }
    }
  }

  /// 返回动画开始时即取消资格，不能只依赖稍后的 onClose。
  void cancel({bool notify = true}) {
    if (_closed) return;
    _generation++;
    _cancel?.cancel();
    _cancel = null;
    busy = false;
    reading = false;
    if (notify) update();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_closed) return;
    if (state == AppLifecycleState.resumed) {
      _foreground = true;
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _foreground = false;
      final interrupted = busy && (_isCurrent?.call() ?? false);
      cancel();
      if (interrupted) {
        error = '识别已暂停，请重新识别';
        update();
      }
    }
    // inactive 也可能只是系统粘贴授权，不将它视为退后台。
  }

  @override
  void onClose() {
    if (_closed) return;
    _closed = true;
    _generation++;
    _cancel?.cancel();
    _isCurrent = null;
    _openPlayer = null;
    WidgetsBinding.instance.removeObserver(this);
    _api?.dispose();
    input.dispose();
    super.onClose();
  }
}
