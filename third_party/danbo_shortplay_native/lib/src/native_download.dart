import 'package:flutter/services.dart';
import 'native_types.dart';

abstract interface class ShortplayDownloadReader {
  Future<int> open({
    required String requestId,
    required String url,
    required String keyHex,
  });
  Future<Uint8List> read({
    required String requestId,
    required int offset,
    required int length,
  });
  Future<void> close(String requestId);
}

class MethodChannelShortplayDownloadReader implements ShortplayDownloadReader {
  static const _channel = MethodChannel('danbo/shortplay_download');
  Future<int> availableBytes() async {
    final bytes = await _call<int>('availableBytes', {});
    if (bytes == null || bytes < 0) {
      throw const ShortplayNativeException('可用空间读取失败');
    }
    return bytes;
  }

  Future<T?> _call<T>(String method, Map<String, Object> args) async {
    try {
      return await _channel.invokeMethod<T>(method, args);
    } on PlatformException {
      throw const ShortplayNativeException('缓存数据读取失败，请重试');
    } on MissingPluginException {
      throw const ShortplayNativeException('当前平台暂不支持离线缓存');
    }
  }

  @override
  Future<int> open({
    required String requestId,
    required String url,
    required String keyHex,
  }) async {
    final size = await _call<int>('open', {
      'requestId': requestId,
      'url': url,
      'keyHex': keyHex,
    });
    if (size == null || size <= 0) {
      throw const ShortplayNativeException('缓存文件大小无效');
    }
    return size;
  }

  @override
  Future<Uint8List> read({
    required String requestId,
    required int offset,
    required int length,
  }) async {
    if (offset < 0 || length <= 0 || length > 262144) {
      throw ArgumentError('缓存读取范围无效');
    }
    final bytes = await _call<Uint8List>('read', {
      'requestId': requestId,
      'offset': offset,
      'length': length,
    });
    if (bytes == null || bytes.length > length) {
      throw const ShortplayNativeException('缓存数据无效');
    }
    return bytes;
  }

  @override
  Future<void> close(String requestId) =>
      _call<void>('close', {'requestId': requestId});
}
