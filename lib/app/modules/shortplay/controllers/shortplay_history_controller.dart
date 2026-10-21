import 'package:get/get.dart';
import '../../../data/shortplay/shortplay_playback_record.dart';
import '../../../services/shortplay/shortplay_library_service.dart';

class ShortplayHistoryController extends GetxController {
  ShortplayHistoryController({
    required this.library,
    required this.unlock,
    required this.onDenied,
  });
  final ShortplayLibraryService library;
  final Future<bool> Function() unlock;
  final void Function() onDenied;
  List<ShortplayPlaybackRecord> records = const [];
  bool locked = true, _closed = false;
  String error = '';
  Worker? _worker, _errorWorker;
  Future<void>? _authorization;
  int _generation = 0, _identityVersion = 0;
  @override
  void onInit() {
    super.onInit();
    _identityVersion = library.identityVersion;
    _worker = ever(library.revision, (_) {
      if (_closed) return;
      if (_identityVersion != library.identityVersion) {
        _identityVersion = library.identityVersion;
        locked = true;
        records = const [];
        update();
        authorize();
      } else if (!locked) {
        reload();
      }
    });
    _errorWorker = ever(library.error, (_) {
      if (!_closed && !locked) reload();
    });
  }

  @override
  void onReady() {
    super.onReady();
    authorize();
  }

  Future<void> authorize() {
    if (_closed) return Future.value();
    _generation++;
    locked = true;
    error = '';
    records = const [];
    update();
    if (_authorization != null) return _authorization!;
    final pending = _authorizeLatest();
    _authorization = pending;
    pending.then<void>(
      (_) {
        if (identical(_authorization, pending)) _authorization = null;
      },
      onError: (Object error, StackTrace stack) {
        if (identical(_authorization, pending)) _authorization = null;
      },
    );
    return pending;
  }

  Future<void> _authorizeLatest() async {
    while (!_closed) {
      final generation = _generation;
      try {
        final allowed = await unlock();
        if (_closed) return;
        // 等旧锁路由真正退出后，仅对最新身份再验证；不叠加同名锁页。
        if (generation != _generation) continue;
        if (!allowed) {
          onDenied();
          return;
        }
        locked = false;
        reload();
        return;
      } catch (_) {
        if (_closed) return;
        if (generation != _generation) continue;
        error = '访问验证失败，请重试';
        update();
        return;
      }
    }
  }

  void reload() {
    if (_closed || locked) return;
    try {
      records = library.records;
      error = library.error.value;
    } catch (_) {
      error = '短剧记录无法读取，原数据已保留';
    }
    update();
  }

  Future<void> delete(String id) => _change(() => library.deleteRecord(id));
  Future<void> clear() => _change(library.clearRecords);
  Future<void> _change(Future<void> Function() operation) async {
    if (_closed || locked) return;
    try {
      await operation();
    } catch (_) {
      error = '记录删除失败，请重试';
    }
    if (!_closed) reload();
  }

  @override
  void onClose() {
    _closed = true;
    _generation++;
    _worker?.dispose();
    _errorWorker?.dispose();
    super.onClose();
  }
}
