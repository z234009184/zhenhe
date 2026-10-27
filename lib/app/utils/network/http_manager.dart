import 'package:zhenhe/app/utils/app_constants.dart';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:dio_cache_interceptor/dio_cache_interceptor.dart';
import 'package:flutter/foundation.dart';
import 'package:http_cache_hive_store/http_cache_hive_store.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pretty_dio_logger/pretty_dio_logger.dart';
import '../../../app_session.dart';
import 'interceptor/error_interceptor.dart';
import 'interceptor/request_interceptor.dart';
import 'interceptor/douban_block_interceptor.dart';

export 'http_api.dart';
export 'package:dio/dio.dart';

class Http {
  static late final Dio dio;
  final CancelToken _cancelToken = CancelToken();
  final MemCacheStore _uncachedStore = MemCacheStore();
  late CacheStore cacheStore;
  late CacheOptions cacheOptions;

  // 日志级别控制
  static bool enableSupabaseLogs = false;
  static bool enableBinaryLogs = false;

  Dio get dioInstance => Http.dio;

  /// 敏感领域请求复用宿主连接配置，但不继承日志或持久化缓存拦截器。
  /// 新客户端使用独立 adapter，释放时不会关闭全局 Dio 的连接。
  static Dio createSensitiveClient() => Dio(
    dio.options.copyWith(
      headers: {
        for (final entry in dio.options.headers.entries)
          if (!{
            'authorization',
            'cookie',
            'x-dusa',
          }.contains(entry.key.toLowerCase()))
            entry.key: entry.value,
      },
      extra: {'sensitive': true},
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 30),
      followRedirects: false,
    ),
  );

  /// 构建不访问持久化缓存的请求配置。
  ///
  /// `CachePolicy.noCache` 的响应阶段仍会删除同键缓存，因此必须显式覆盖
  /// 为进程内 Store，避免搜索等实时请求受到 Hive 状态影响。
  Options buildUncachedOptions() {
    return cacheOptions
        .copyWith(
          policy: CachePolicy.noCache,
          store: _uncachedStore,
          hitCacheOnErrorCodes: const <int>[],
          hitCacheOnNetworkFailure: false,
        )
        .toOptions();
  }

  /// 通过 Store 自身的读写锁安全清理持久化 HTTP 缓存。
  Future<void> clearPersistentCache() {
    return cacheStore.clean(staleOnly: false);
  }

  Options forceCacheOptions(String url) {
    DateTime today = DateTime.now();
    String year = today.year.toString().padLeft(4, '0'); // 2025
    String month = (today.month).toString().padLeft(2, '0'); // 09
    String day = (today.day).toString().padLeft(2, '0'); // 20
    String result = '$year-$month-$day';
    String? cacheDate = app.storage.read(url);
    if (result == cacheDate) {
      // 使用 request 替代 forceCache，允许先走网络、再使用缓存
      // forceCache 在缓存为空或损坏时会直接失败，导致骨架屏永久显示
      // request 策略配合 hitCacheOnNetworkFailure 可在网络失败时回退缓存
      return cacheOptions.copyWith(policy: CachePolicy.request).toOptions();
    } else {
      app.storage.write(url, result);
      return cacheOptions.copyWith(policy: CachePolicy.request).toOptions();
    }
  }

  Future<void> setup() async {
    BaseOptions op = BaseOptions(
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 30),
      sendTimeout: const Duration(seconds: 15),
      headers: {
        'User-Agent':
            'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/134.0.0.0 Safari/537.36',
      },
    );

    // 使用 await 替代 .then()，确保 Dio 实例在 setup() 返回前完成创建
    // 修复：之前 .then() 不会被 await 等待，导致 Dio 未初始化就开始发送请求
    final documentDir = await getApplicationDocumentsDirectory();
    final cachePath = '${documentDir.path}/${AppConstants.cachePath}';

    cacheStore = await _createCacheStore(cachePath);

    cacheOptions = CacheOptions(
      store: cacheStore,
      policy: CachePolicy.request,
      hitCacheOnErrorCodes: const [500],
      hitCacheOnNetworkFailure: true,
      maxStale: const Duration(days: 3),
      priority: CachePriority.high,
      cipher: null,
      keyBuilder: CacheOptions.defaultCacheKeyBuilder,
      allowPostMethod: false,
    );

    dio = Dio(op);
    // 添加拦截器
    dio.interceptors.add(RequestInterceptor());
    dio.interceptors.add(DoubanBlockInterceptor());
    dio.interceptors.add(ErrorInterceptor());
    dio.interceptors.add(DioCacheInterceptor(options: cacheOptions));
    if (kDebugMode) {
      dio.interceptors.add(
        PrettyDioLogger(
          requestHeader: false,
          requestBody: false,
          responseBody: true,
          responseHeader: false,
          error: true,
          compact: true,
          maxWidth: 90,
          enabled: kDebugMode,
          filter: (options, args) {
            if (options.extra['sensitive'] == true) return false;
            final path = options.path.toLowerCase();
            if (path.contains('.m3u') || path.contains('m3u')) {
              return false;
            }
            return !args.isResponse || !args.hasUint8ListData;
          },
        ),
      );
    }

    dio.httpClientAdapter = IOHttpClientAdapter(
      createHttpClient: () {
        final client = HttpClient();
        client.badCertificateCallback =
            (X509Certificate cert, String host, int port) => true;
        return client;
      },
    );
  }

  Future<CacheStore> _createCacheStore(String cachePath) async {
    final lockFile = File('$cachePath/dio_cache.lock');
    RandomAccessFile? randomAccessFile;

    try {
      await lockFile.parent.create(recursive: true);
      randomAccessFile = await lockFile.open(mode: FileMode.append);
      await randomAccessFile.lock(FileLock.exclusive);
      await randomAccessFile.unlock();
      return HiveCacheStore(cachePath);
    } on FileSystemException catch (e) {
      debugPrint('Hive缓存被占用，临时使用内存缓存: $e');
      return MemCacheStore();
    } catch (e) {
      debugPrint('Hive缓存初始化失败，清除损坏缓存: $e');
      final cacheDir = Directory(cachePath);
      if (await cacheDir.exists()) {
        await cacheDir.delete(recursive: true);
      }
      return HiveCacheStore(cachePath);
    } finally {
      await randomAccessFile?.close();
    }
  }

  // Future getSystemProxy() async {
  //   if (Platform.isMacOS || Platform.isWindows || Platform.isLinux || Platform.isFuchsia) return;
  //   if (kReleaseMode) return;
  //   // 在调试模式下需要抓包调试，所以我们使用代理，并禁用HTTPS证书校验
  //   try {
  //     ProxySetting proxy = await NativeProxyReader.proxySetting;
  //     logger.w('系统代理：${proxy.host}:${proxy.port}');
  //     if (proxy.host == null || proxy.port == null) return;
  //     dio.httpClientAdapter = IOHttpClientAdapter(
  //       createHttpClient: () {
  //         final client = HttpClient();
  //         client.findProxy = (uri) {
  //           return "PROXY ${proxy.host}:${proxy.port}";
  //         };
  //         //代理工具会提供一个抓包的自签名证书，会通不过证书校验，所以我们禁用证书校验
  //         client.badCertificateCallback =
  //             (X509Certificate cert, String host, int port) => true;
  //         return client;
  //       }
  //     );
  //   } catch (e) {
  //     logger.e(e);
  //   }
  // }

  void cancelRequest({required CancelToken token}) {
    _cancelToken.cancel('手动取消请求');
  }

  Future<void> dispose() async {
    await Future.wait<void>([cacheStore.close(), _uncachedStore.close()]);
  }

  Future<T> get<T>(
    String path, {
    Map<String, dynamic>? params,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    Options requestOptions =
        options ?? Options(contentType: Headers.formUrlEncodedContentType);

    // 如果是豆瓣 API,添加特定的 headers
    if (path.contains('movie.douban.com')) {
      final headers = Map<String, dynamic>.from(requestOptions.headers ?? {});
      headers['User-Agent'] =
          'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/143.0.0.0 Safari/537.36';
      headers['Referer'] = 'https://movie.douban.com';
      requestOptions = requestOptions.copyWith(headers: headers);
    }

    Response response = await dio.get<T>(
      path,
      queryParameters: params,
      options: requestOptions,
      cancelToken: cancelToken ?? _cancelToken,
    );
    return response.data;
  }

  Future<T> post<T>(
    String path, {
    Map<String, dynamic>? queryParams,
    dynamic data,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    Options requestOptions =
        options ?? Options(contentType: Headers.jsonContentType);
    Response response = await dio.post<T>(
      path,
      queryParameters: queryParams,
      data: data,
      options: requestOptions,
      cancelToken: cancelToken ?? _cancelToken,
    );
    return response.data;
  }
}
