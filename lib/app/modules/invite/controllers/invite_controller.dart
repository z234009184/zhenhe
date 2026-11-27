import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:share_plus/share_plus.dart';
import 'package:zhenhe/app/data/coin/coin_models.dart';
import 'package:zhenhe/app/services/coin_api.dart';
import 'package:zhenhe/app/services/coin_service.dart';
import 'package:zhenhe/app/utils/invite_link.dart';

class InviteController extends GetxController {
  static const pageSize = 20;
  final CoinService _coins = Get.find<CoinService>();
  final invitees = <InviteeRecord>[].obs;
  final settings = Rxn<MembershipSettings>();
  final actionMessage = RxnString();
  final loading = false.obs;
  final loadingMore = false.obs;
  final hasMore = true.obs;
  final Rx<String?> error = Rx<String?>(null);
  final scrollController = ScrollController();
  int _generation = 0;
  Worker? _walletWorker;

  CoinWallet? get wallet => _coins.wallet.value;
  String? get inviteLink => InviteLink.build(wallet?.inviteCode ?? '');

  @override
  void onInit() {
    super.onInit();
    scrollController.addListener(_onScroll);
    _walletWorker = ever(_coins.wallet, (value) {
      if (isClosed || value != null) return;
      ++_generation;
      invitees.clear();
      settings.value = null;
      loading.value = false;
      loadingMore.value = false;
      hasMore.value = false;
      error.value = '请先登录';
    });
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
    final firstPage = invitees.isEmpty;
    if (firstPage) {
      loading.value = true;
    } else {
      loadingMore.value = true;
    }
    error.value = null;
    try {
      if (firstPage) {
        await _coins.refresh();
        if (isClosed || generation != _generation) return;
        final result = await _coins.loadSettings();
        if (isClosed || generation != _generation) return;
        settings.value = result;
      }
      final page = await _coins.loadInvitees(
        limit: pageSize,
        offset: invitees.length,
      );
      if (isClosed || generation != _generation) return;
      invitees.addAll(page);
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

  Future<void> copyCode() async {
    final code = wallet?.inviteCode ?? '';
    if (isClosed || code.isEmpty) return;
    try {
      await Clipboard.setData(ClipboardData(text: code));
      if (!isClosed) actionMessage.value = '邀请码已复制';
    } catch (_) {
      if (!isClosed) actionMessage.value = '复制失败，请稍后重试';
    }
  }

  Future<void> share({Rect? sharePositionOrigin}) async {
    final text = InviteLink.shareText(wallet?.inviteCode ?? '');
    if (isClosed || text == null) return;
    try {
      final result = await SharePlus.instance.share(
        ShareParams(text: text, sharePositionOrigin: sharePositionOrigin),
      );
      if (!isClosed &&
          text == InviteLink.shareText(wallet?.inviteCode ?? '') &&
          result.status == ShareResultStatus.unavailable) {
        actionMessage.value = '当前系统未提供分享结果，可复制邀请链接发送给好友';
      }
    } catch (_) {
      if (!isClosed) actionMessage.value = '分享失败，请稍后重试';
    }
  }

  Future<void> copyLink() async {
    final link = inviteLink;
    if (isClosed || link == null) return;
    try {
      await Clipboard.setData(ClipboardData(text: link));
      if (!isClosed && inviteLink == link) actionMessage.value = '邀请链接已复制';
    } catch (_) {
      if (!isClosed && inviteLink == link) {
        actionMessage.value = '复制失败，请稍后重试';
      }
    }
  }

  @override
  void onClose() {
    ++_generation;
    _walletWorker?.dispose();
    scrollController.removeListener(_onScroll);
    scrollController.dispose();
    super.onClose();
  }
}
