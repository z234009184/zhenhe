import 'dart:async';
import 'dart:io';

import 'package:flutter_tts/flutter_tts.dart';

abstract interface class ReadingTtsEngine {
  Future<void> configure(double rate, Map<String, String> voice);
  Future<void> speak(String text);
  Future<void> stop();
  Future<List<Map<String, String>>> voices();
}

/// 仅报告正在播报的片段内 UTF-16 位置，预合成不得触发。
abstract interface class ReadingTtsProgressEngine implements ReadingTtsEngine {
  Future<void> speakWithProgress(
    String text,
    void Function(int offset) onProgress,
  );
}

/// 支持在线音频准备的可选能力，保留系统引擎及既有注入接口兼容。
abstract interface class PreparedReadingTtsEngine implements ReadingTtsEngine {
  Future<void> beginSession(String userId);
  Future<void> prepare(String text);
  Future<void> release(String text);
  Future<void> dispose();
}

class FlutterReadingTtsEngine implements ReadingTtsProgressEngine {
  FlutterReadingTtsEngine() : _tts = FlutterTts();

  final FlutterTts _tts;
  bool _initialized = false;
  Future<void>? _initializing;
  Completer<void>? _cancel;

  Future<void> _initialize() async {
    if (_initialized) return;
    final pending = _initializing;
    if (pending != null) return pending;
    final future = _initializeOnce();
    _initializing = future;
    try {
      await future;
    } finally {
      _initializing = null;
    }
  }

  Future<void> _initializeOnce() async {
    if (Platform.isLinux) throw StateError('当前平台暂不支持系统朗读');
    await _tts.awaitSpeakCompletion(true);
    if (!Platform.isWindows &&
        await _tts.isLanguageAvailable('zh-CN') == false) {
      throw StateError('设备缺少中文语音，请在系统设置中安装中文语音');
    }
    final language = await _tts.setLanguage('zh-CN');
    if (language == 0 || language == false) {
      throw StateError('无法启用中文语音，请检查系统语音引擎');
    }
    if (Platform.isIOS) await _tts.setSharedInstance(true);
    _initialized = true;
  }

  @override
  Future<void> configure(double rate, Map<String, String> voice) async {
    await _initialize();
    await _tts.setSpeechRate(rate);
    if (voice.isNotEmpty) await _tts.setVoice(voice);
  }

  @override
  Future<void> speak(String text) => speakWithProgress(text, (_) {});

  @override
  Future<void> speakWithProgress(
    String text,
    void Function(int offset) onProgress,
  ) async {
    await _initialize();
    final cancel = _cancel = Completer<void>();
    _tts.setProgressHandler((spoken, start, end, word) {
      if (identical(_cancel, cancel) && !cancel.isCompleted && spoken == text) {
        onProgress(start.clamp(0, text.length));
      }
    });
    // iOS 的 didCancel 不会完成 awaitSpeakCompletion 对应的 Future。
    try {
      final result = await Future.any<Object?>([
        _tts.speak(text),
        cancel.future.then<Object?>((_) => null),
      ]);
      if (result == null && cancel.isCompleted) return;
      if (result != 1) throw StateError('系统语音朗读失败');
    } finally {
      if (identical(_cancel, cancel)) {
        _cancel = null;
        _tts.setProgressHandler((_, _, _, _) {});
      }
    }
  }

  @override
  Future<void> stop() async {
    final cancel = _cancel;
    _cancel = null;
    _tts.setProgressHandler((_, _, _, _) {});
    if (cancel != null && !cancel.isCompleted) cancel.complete();
    if (_initialized) await _tts.stop();
  }

  @override
  Future<List<Map<String, String>>> voices() async {
    await _initialize();
    final raw = await _tts.getVoices;
    if (raw is! List) return [];
    return raw
        .whereType<Map>()
        .map((item) {
          final map = <String, String>{};
          for (final key in ['name', 'locale', 'identifier']) {
            if (item[key] != null) map[key] = item[key].toString();
          }
          return map;
        })
        .where((item) => item['locale']?.toLowerCase().startsWith('zh') == true)
        .toList();
  }
}
