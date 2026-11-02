import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:zhenhe/app/data/coin/coin_models.dart';
import 'package:zhenhe/app/services/coin_api.dart';
import 'package:zhenhe/app/services/coin_service.dart';

class CoinLedgerController extends GetxController {
  static const pageSize = 20;
  final entries = <CoinLedgerEntry>[].obs;
  final loading = false.obs;
  final loadingMore = false.obs;
  final hasMore = true.obs;
  final Rx<String?> error = Rx<String?>(null);
  final scrollController = ScrollController();
  final CoinService _coins = Get.find<CoinService>();
  int _generation = 0;

  @override
  void onInit() {
    super.onInit();
    scrollController.addListener(_onScroll);
    loadMore();
  }

  void _onScroll() {
    if (!isClosed &&
        scrollController.hasClients &&
        scrollController.position.extentAfter < 200 &&
        error.value == null) {
      loadMore();
    }
  }

  Future<void> loadMore() async {
    if (isClosed || loading.value || loadingMore.value || !hasMore.value) {
      return;
    }
    final generation = ++_generation;
    final firstPage = entries.isEmpty;
    if (firstPage) {
      loading.value = true;
    } else {
      loadingMore.value = true;
    }
    error.value = null;
    try {
      final page = await _coins.loadLedger(
        before: firstPage ? null : entries.last.createdAt,
        limit: pageSize,
      );
      if (isClosed || generation != _generation) return;
      entries.addAll(page);
      hasMore.value = page.length == pageSize;
    } catch (failure) {
      if (isClosed || generation != _generation) return;
      final mapped = SupabaseCoinApi.mapError(failure);
      error.value = mapped is CoinException ? mapped.message : '加载失败，请稍后重试';
    } finally {
      if (!isClosed && generation == _generation) {
        loading.value = false;
        loadingMore.value = false;
      }
    }
  }

  @override
  void onClose() {
    ++_generation;
    scrollController.removeListener(_onScroll);
    scrollController.dispose();
    super.onClose();
  }
}
