import 'dart:async';
import 'package:dio/dio.dart';
import 'package:get/get.dart';
import '../../../data/reading/reading_book.dart';
import '../../../services/reading/reading_engine.dart';
import 'reading_session.dart';

class ReadingDetailController extends GetxController {
  ReadingDetailController(this.session, this.book);
  final ReadingSession session;
  final ReadingBook? book;
  final loading = true.obs, error = ''.obs;
  final loginRequired = false.obs;
  CancelToken? _token;
  int _generation = 0;
  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  Future<void> load() async {
    if (book == null) {
      error.value = '书籍参数无效，请返回重新选择';
      loading.value = false;
      return;
    }
    final generation = ++_generation;
    CancelToken? local;
    loading.value = true;
    error.value = '';
    loginRequired.value = false;
    try {
      if (_token != null && !_token!.isCancelled) _token!.cancel();
      final t = session.token();
      _token = local = t;
      await session.openBook(book!, t);
    } catch (e) {
      if (!isClosed && session.active && generation == _generation) {
        error.value = ReadingSession.message(e);
        loginRequired.value = e is ReadingSiteLoginRequired;
      }
    } finally {
      if (local != null) session.release(local);
      if (!isClosed && generation == _generation) loading.value = false;
    }
  }

  @override
  void onClose() {
    _generation++;
    if (_token != null && !_token!.isCancelled) _token!.cancel();
    super.onClose();
  }
}
