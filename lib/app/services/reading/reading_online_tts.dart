import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_media_kit/just_audio_media_kit.dart';
import 'package:path_provider/path_provider.dart';

import 'reading_tts_engine.dart';
import '../../data/reading/reading_speech.dart';

/// 独立客户端不安装应用登录、Cookie、缓存或正文日志拦截器。
class OnlineSpeechClient {
  OnlineSpeechClient({
    HttpClientAdapter? adapter,
    String endpoint = const String.fromEnvironment(
      'READING_TTS_ENDPOINT',
      defaultValue: 'https://tts.wangwangit.com/v1/audio/speech',
    ),
    this.retryDelay = const Duration(milliseconds: 600),
  }) : _endpoint = Uri.parse(endpoint),
       _dio = Dio(BaseOptions(connectTimeout: const Duration(seconds: 15))) {
    if (_endpoint.scheme != 'https' || _endpoint.host.isEmpty) {
      throw ArgumentError('在线朗读服务必须使用 HTTPS');
    }
    if (adapter != null) _dio.httpClientAdapter = adapter;
  }

  static const voice = 'zh-CN-YunzeNeural';
  final Uri _endpoint;
  final Dio _dio;
  final Duration retryDelay;

  Future<List<int>> synthesize(
    String text,
    double speed,
    CancelToken token,
  ) async {
    for (var attempt = 0; attempt < 2; attempt++) {
      _checkCancelled(token);
      try {
        final response = await _dio.post<List<int>>(
          _endpoint.toString(),
          data: {
            'input': text,
            'voice': voice,
            'speed': speed,
            'pitch': '0',
            'style': 'general',
          },
          cancelToken: token,
          options: Options(
            responseType: ResponseType.bytes,
            contentType: Headers.jsonContentType,
            sendTimeout: const Duration(seconds: 15),
            receiveTimeout: const Duration(seconds: 30),
            followRedirects: false,
            headers: {
              'Origin': _endpoint.origin,
              'Referer': '${_endpoint.origin}/',
              'User-Agent': 'Mozilla/5.0',
            },
          ),
        );
        _checkCancelled(token);
        final bytes = response.data ?? const <int>[];
        final type = response.headers.value(Headers.contentTypeHeader) ?? '';
        final mp3 =
            bytes.length >= 4 &&
            ((bytes[0] == 0xff && (bytes[1] & 0xe0) == 0xe0) ||
                (bytes[0] == 0x49 && bytes[1] == 0x44 && bytes[2] == 0x33));
        if (!type.toLowerCase().startsWith('audio/') || !mp3) {
          throw StateError('在线朗读返回了无效音频，请重试或切换系统朗读');
        }
        return bytes;
      } on DioException catch (error) {
        if (CancelToken.isCancel(error)) rethrow;
        final status = error.response?.statusCode;
        final temporary =
            status == 429 ||
            (status != null && status >= 500) ||
            {
              DioExceptionType.connectionTimeout,
              DioExceptionType.sendTimeout,
              DioExceptionType.receiveTimeout,
              DioExceptionType.connectionError,
            }.contains(error.type);
        if (attempt == 0 && temporary) {
          await Future.any([
            Future<void>.delayed(retryDelay),
            token.whenCancel,
          ]);
          continue;
        }
        throw StateError(
          status == null
              ? '在线合成连接失败，请重试或切换系统朗读'
              : '在线合成失败（HTTP $status），请重试或切换系统朗读',
        );
      }
    }
    throw StateError('在线合成失败，请重试');
  }

  void close() => _dio.close(force: true);
}

abstract interface class ReadingSpeechAudioPlayer {
  /// 完成播放或停止后返回，而不是在开始播放时返回。
  Future<void> playFile(String path);
  Future<void> stop();
  Future<void> dispose();
}

abstract interface class ReadingSpeechProgressPlayer
    implements ReadingSpeechAudioPlayer {
  Future<void> playFileWithProgress(
    String path,
    void Function(Duration position, Duration duration) onProgress,
  );
}

class _JustAudioSpeechPlayer implements ReadingSpeechProgressPlayer {
  AudioPlayer? _player;
  int _generation = 0;

  AudioPlayer get player {
    if (_player == null) {
      if (Platform.isWindows || Platform.isLinux) {
        JustAudioMediaKit.ensureInitialized();
      }
      // 媒体中断统一交给 MediaPlaybackCoordinator，避免插件私自续播。
      _player = AudioPlayer(
        handleInterruptions: false,
        handleAudioSessionActivation: false,
      );
    }
    return _player!;
  }

  @override
  Future<void> playFile(String path) => playFileWithProgress(path, (_, _) {});

  @override
  Future<void> playFileWithProgress(
    String path,
    void Function(Duration position, Duration duration) onProgress,
  ) async {
    final generation = ++_generation;
    final current = player;
    await current.setFilePath(path);
    if (generation != _generation) return;
    final subscription = current.positionStream.listen((position) {
      final duration = current.duration;
      if (generation == _generation &&
          current.playing &&
          current.processingState == ProcessingState.ready &&
          duration != null) {
        onProgress(position, duration);
      }
    });
    try {
      await current.play();
    } finally {
      await subscription.cancel();
    }
    // just_audio 完成后 playing 仍为 true；卸载旧源才能正确等待下一段，
    // 同时释放 Windows 文件句柄，之后才允许服务删除当前音频。
    if (generation == _generation) await current.stop();
  }

  @override
  Future<void> stop() async {
    _generation++;
    await _player?.stop();
  }

  @override
  Future<void> dispose() async {
    _generation++;
    await _player?.dispose();
    _player = null;
  }
}

/// 当前片段和一个前瞻片段由服务驱动；合成串行且同一片段只请求一次。
class OnlineReadingTtsEngine
    implements PreparedReadingTtsEngine, ReadingTtsProgressEngine {
  OnlineReadingTtsEngine({
    OnlineSpeechClient? client,
    ReadingSpeechAudioPlayer? player,
    Future<Directory> Function()? temporaryDirectory,
  }) : _client = client ?? OnlineSpeechClient(),
       _player = player ?? _JustAudioSpeechPlayer(),
       _temporaryDirectory = temporaryDirectory ?? getTemporaryDirectory;

  final OnlineSpeechClient _client;
  final ReadingSpeechAudioPlayer _player;
  final Future<Directory> Function() _temporaryDirectory;
  final _files = <String, Future<File>>{};
  CancelToken _token = CancelToken();
  Future<void> _queue = Future<void>.value();
  Future<void> _stopping = Future<void>.value();
  Directory? _directory;
  double _rate = 1;
  bool _disposed = false;
  int _sessionGeneration = 0;

  @override
  Future<void> beginSession(String userId) async {
    final stopped = stop();
    final generation = _sessionGeneration;
    await stopped;
    if (generation != _sessionGeneration) throw StateError('朗读任务已取消');
    if (_disposed) throw StateError('朗读引擎已关闭');
    final token = _token = CancelToken();
    final root = await _temporaryDirectory();
    _checkCancelled(token);
    final account = sha256.convert(utf8.encode(userId)).toString();
    final parent = await Directory(
      '${root.path}/reading_tts/$account',
    ).create(recursive: true);
    final directory = await parent.createTemp('session_');
    if (token.isCancelled) {
      await directory.delete(recursive: true);
      _checkCancelled(token);
    }
    _directory = directory;
  }

  @override
  Future<void> configure(double rate, Map<String, String> voice) async {
    _rate = rate.clamp(.5, 2);
  }

  String _key(String text) =>
      sha256.convert(utf8.encode('$_rate/$text')).toString();

  Future<File> _prepare(String text) {
    final key = _key(text);
    return _files.putIfAbsent(key, () {
      final token = _token;
      final directory = _directory;
      final rate = _rate;
      final work = _queue.then((_) async {
        _checkCancelled(token);
        if (directory == null || _disposed) throw StateError('在线朗读尚未准备');
        final bytes = await _client.synthesize(text, rate, token);
        _checkCancelled(token);
        final file = File('${directory.path}/$key.mp3');
        await file.writeAsBytes(bytes, flush: true);
        if (token.isCancelled) {
          if (await file.exists()) await file.delete();
          _checkCancelled(token);
        }
        return file;
      });
      // 失败由调用者消费，串行队列本身必须仍可继续及等待清理。
      _queue = work.then<void>((_) {}, onError: (Object _, StackTrace __) {});
      return work;
    });
  }

  @override
  Future<void> prepare(String text) async {
    await _prepare(text);
  }

  @override
  Future<void> speak(String text) => speakWithProgress(text, (_) {});

  @override
  Future<void> speakWithProgress(
    String text,
    void Function(int offset) onProgress,
  ) async {
    final token = _token;
    final file = await _prepare(text);
    _checkCancelled(token);
    final player = _player;
    if (player is ReadingSpeechProgressPlayer) {
      final timing = ReadingSpeechTiming(text);
      var active = true;
      try {
        await player.playFileWithProgress(file.path, (position, duration) {
          if (active && !token.isCancelled) {
            onProgress(timing.offsetAt(position, duration));
          }
        });
      } finally {
        active = false;
      }
    } else {
      await player.playFile(file.path);
    }
  }

  @override
  Future<void> release(String text) async {
    final pending = _files.remove(_key(text));
    if (pending == null) return;
    final file = await pending;
    if (await file.exists()) await file.delete();
  }

  @override
  Future<void> stop() {
    _sessionGeneration++;
    _token.cancel();
    final directory = _directory;
    _directory = null;
    _files.clear();
    final queue = _queue;
    final previous = _stopping;
    final stopping = () async {
      await previous;
      try {
        await _player.stop();
      } finally {
        await queue;
        if (directory != null && await directory.exists()) {
          await directory.delete(recursive: true);
        }
      }
    }();
    _stopping = stopping.then<void>(
      (_) {},
      onError: (Object _, StackTrace __) {},
    );
    return stopping;
  }

  @override
  Future<List<Map<String, String>>> voices() async => const [];

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    try {
      await stop();
    } finally {
      try {
        await _player.dispose();
      } finally {
        _client.close();
      }
    }
  }
}

void _checkCancelled(CancelToken token) {
  if (token.isCancelled) throw token.cancelError!;
}
