import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:path/path.dart' as p;

import '../../../../app_session.dart';
import '../../../design/components/zh_dialogs.dart';
import '../../../routes/app_pages.dart';
import '../../../utils/toast_util.dart';
import '../models/local_play_item.dart';

/// 播放器工具首页状态：本机文件选择、链接输入与最近播放。
class LocalPlayerHomeController extends GetxController {
  LocalPlayerHomeController({GetStorage? storage})
    : _storage = storage ?? GetStorage();

  static const storageKey = 'local_player_recent_v1';
  static const maxRecentItems = 30;

  final GetStorage _storage;
  final RxList<LocalPlayItem> recent = <LocalPlayItem>[].obs;
  final RxBool isPicking = false.obs;

  @override
  void onInit() {
    super.onInit();
    _load();
  }

  /// 校验并归一化用户输入的播放链接，返回 null 表示合法。
  static String? validateHttpUrl(String raw) {
    final value = raw.trim();
    if (value.isEmpty) return '请输入播放链接';
    final uri = Uri.tryParse(value);
    if (uri == null) return '链接格式不正确';
    if (uri.scheme != 'http' && uri.scheme != 'https') {
      return '仅支持 http 或 https 链接';
    }
    if (uri.host.isEmpty) return '链接缺少主机名';
    return null;
  }

  void _load() {
    final stored = _storage.read(storageKey);
    if (stored is! List) return;
    recent.assignAll(
      stored
          .map(LocalPlayItem.fromJson)
          .whereType<LocalPlayItem>()
          .toList(growable: false),
    );
  }

  Future<void> pickLocalVideo() async {
    if (isPicking.value) return;
    isPicking.value = true;
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.video,
        allowMultiple: false,
        withData: false,
      );
      final file = result?.files.singleOrNull;
      final path = file?.path;
      if (path == null || path.isEmpty) return;
      if (!await File(path).exists()) {
        ToastUtil.show('文件不存在或不可访问');
        return;
      }
      openPlayback(
        LocalPlayRequest(isFile: true, target: path, title: p.basename(path)),
      );
    } catch (error) {
      ToastUtil.show('打开文件失败');
      logger.w('播放器工具选择文件失败: ${error.runtimeType}');
    } finally {
      isPicking.value = false;
    }
  }

  Future<void> inputLink(BuildContext context) async {
    final input = await showZhInput(
      context: context,
      title: '播放网络链接',
      message: '支持 m3u8 与常见直链视频地址',
      hint: 'https://example.com/video.m3u8',
      confirmLabel: '播放',
    );
    if (input == null) return;
    final error = validateHttpUrl(input);
    if (error != null) {
      ToastUtil.show(error);
      return;
    }
    final url = input.trim();
    openPlayback(
      LocalPlayRequest(isFile: false, target: url, title: _titleForUrl(url)),
    );
  }

  String _titleForUrl(String url) {
    final uri = Uri.tryParse(url);
    final lastSegment = uri?.pathSegments.isNotEmpty == true
        ? uri!.pathSegments.last
        : '';
    return lastSegment.isEmpty ? '网络视频' : lastSegment;
  }

  void openPlayback(LocalPlayRequest request) {
    Get.toNamed(Routes.LOCAL_PLAYER, arguments: request);
  }

  void playRecent(LocalPlayItem item) {
    openPlayback(
      LocalPlayRequest(
        isFile: item.isFile,
        target: item.target,
        title: item.title,
        positionMs: item.positionMs,
      ),
    );
  }

  /// 播放器回报进度时更新最近播放。
  void rememberPlayback(LocalPlayRequest request, Duration position) {
    final item = request.toItem().copyWith(positionMs: position.inMilliseconds);
    final next = [
      item,
      ...recent.where((e) => e.storageKey != item.storageKey),
    ];
    recent.assignAll(next.take(maxRecentItems).toList(growable: false));
    _persist();
  }

  void removeItem(LocalPlayItem item) {
    recent.removeWhere((e) => e.storageKey == item.storageKey);
    _persist();
  }

  void clearRecent() {
    recent.clear();
    _persist();
  }

  void _persist() {
    unawaited(
      Future<void>(() async {
        await _storage.write(
          storageKey,
          recent.map((e) => e.toJson()).toList(growable: false),
        );
      }).catchError((Object error) {
        logger.w('最近播放写入失败: ${error.runtimeType}');
      }),
    );
  }
}
