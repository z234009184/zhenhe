import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher_string.dart';
import 'package:zhenhe/app/data/coin/coin_models.dart';
import 'package:zhenhe/app/design/components/zh_dialogs.dart';
import 'package:zhenhe/app/routes/app_pages.dart';
import 'package:zhenhe/app/services/coin_api.dart';
import 'package:zhenhe/app/services/coin_service.dart';
import 'package:zhenhe/app/services/vip_service.dart';
import 'package:zhenhe/app_session.dart';

import '../views/coin_recharge_sheet.dart';

class VipController extends GetxController {
  VipController({
    String Function()? emailProvider,
    String? Function()? userIdProvider,
  }) : _emailProvider = emailProvider ?? (() => app.getCurrentUserEmail()),
       _userIdProvider =
           userIdProvider ?? (() => app.supabase.client.auth.currentUser?.id);

  final String Function() _emailProvider;
  final String? Function() _userIdProvider;
  final CoinService coins = Get.find<CoinService>();
  final VipService vipService = Get.find<VipService>();
  final plans = <VipPlan>[].obs;
  final packages = <CoinPackage>[].obs;
  final catalogLoading = false.obs;
  final Rx<String?> catalogError = Rx<String?>(null);
  final exchanging = false.obs;
  final Rx<String?> exchangeMessage = Rx<String?>(null);
  final savingQrcode = false.obs;
  final _downloadCancel = CancelToken();
  final _dio = Dio();
  bool _rechargeOpen = false;

  bool get isMember => coins.wallet.value?.isVip == true || app.isVipUser.value;
  bool get available => vipService.isVipPublicEnabled || isMember;
  int get balance => coins.wallet.value?.coinBalance ?? 0;

  static String dateText(DateTime date) =>
      date.toLocal().toIso8601String().substring(0, 10);

  @override
  void onInit() {
    super.onInit();
    loadCatalog();
  }

  Future<void> loadCatalog() async {
    if (isClosed || catalogLoading.value) return;
    catalogLoading.value = true;
    catalogError.value = null;
    try {
      final results = await Future.wait<dynamic>([
        coins.loadPlans(),
        coins.loadPackages(),
        coins.refresh(),
      ]);
      if (isClosed) return;
      plans.assignAll(
        (results[0] as List<VipPlan>).where((p) => p.enabled).toList()
          ..sort((a, b) => a.sort.compareTo(b.sort)),
      );
      packages.assignAll(
        (results[1] as List<CoinPackage>).where((p) => p.enabled).toList()
          ..sort((a, b) => a.sort.compareTo(b.sort)),
      );
    } catch (error) {
      if (!isClosed) catalogError.value = _message(error);
    } finally {
      if (!isClosed) catalogLoading.value = false;
    }
  }

  Future<void> exchange(VipPlan plan) async {
    if (isClosed || exchanging.value || !available || !plan.enabled) return;
    if (coins.wallet.value == null || balance < plan.coinCost) {
      showZhToast('金币不足，请先充值金币');
      return;
    }
    final context = Get.context;
    if (context == null) return;
    exchanging.value = true;
    exchangeMessage.value = null;
    try {
      final confirmed = await showZhConfirm(
        context: context,
        title: '兑换「${plan.name}」',
        message: '将消耗 ${plan.coinCost} 金币，兑换后余额 ${balance - plan.coinCost} 金币',
      );
      if (isClosed || !confirmed || !available) return;
      final result = await coins.exchangeVip(plan);
      if (isClosed) return;
      final expiry = result.vipExpireAt;
      exchangeMessage.value = expiry == null
          ? '兑换成功，请刷新会员状态'
          : '兑换成功，会员有效期至 ${dateText(expiry)}';
    } catch (error) {
      if (!isClosed) exchangeMessage.value = _message(error);
    } finally {
      if (!isClosed) exchanging.value = false;
    }
  }

  Future<void> openRecharge(CoinPackage package) async {
    if (isClosed || _rechargeOpen || !available || !package.enabled) return;
    final context = Get.context;
    if (context == null) return;
    _rechargeOpen = true;
    try {
      await showZhSheet<void>(
        context: context,
        title: '扫码付款',
        builder: (_) => CoinRechargeSheet(
          controller: this,
          package: package,
          email: _emailProvider(),
          userId: _userIdProvider() ?? '未登录',
        ),
      );
    } finally {
      if (!isClosed) _rechargeOpen = false;
    }
  }

  void openLedger() {
    if (!isClosed && available) Get.toNamed(Routes.COIN_LEDGER);
  }

  Future<void> openPayment(String channel, String email, String? link) async {
    if (isClosed || !available) return;
    try {
      await Clipboard.setData(ClipboardData(text: email));
      if (isClosed) return;
      showZhToast('已复制账号邮箱，请在付款时备注');
      if (channel == '微信') {
        if (!GetPlatform.isMobile) {
          showZhToast('请使用手机微信扫描二维码完成支付');
          return;
        }
        final opened = await launchUrlString('weixin://scanqrcode');
        if (isClosed) return;
        if (!opened && !await launchUrlString('weixin://') && !isClosed) {
          showZhToast('无法打开微信，请手动扫码');
        }
      } else if (link != null && link.trim().isNotEmpty) {
        final opened = await launchUrlString(
          link.trim(),
          mode: LaunchMode.externalApplication,
        );
        if (!isClosed && !opened) showZhToast('无法打开支付链接，请扫码支付');
      } else {
        showZhToast('支付链接暂未配置，请扫码支付');
      }
    } catch (_) {
      if (!isClosed) showZhToast('无法打开支付应用，请手动扫码');
    }
  }

  Future<void> saveQrcode(String url) async {
    if (isClosed || savingQrcode.value) return;
    savingQrcode.value = true;
    try {
      final dir = await getTemporaryDirectory();
      if (isClosed) return;
      final file = File('${dir.path}/zhenhe_coin_qrcode.png');
      await _dio.download(url, file.path, cancelToken: _downloadCancel);
      if (isClosed) return;
      await SharePlus.instance.share(
        ShareParams(files: [XFile(file.path)], text: '帧盒文音金币充值收款码'),
      );
      if (!isClosed) showZhToast('已打开保存/分享面板');
    } catch (_) {
      if (!isClosed) showZhToast('二维码保存失败，请稍后重试');
    } finally {
      if (!isClosed) savingQrcode.value = false;
    }
  }

  void contactDeveloper() {
    if (isClosed) return;
    HapticFeedback.lightImpact();
    // 与「我的」页保持一致；当前未配置联系方式，不能声称已发送通知。
    showZhToast('联系开发者暂未开放');
  }

  String _message(Object error) {
    final mapped = SupabaseCoinApi.mapError(error);
    return mapped is CoinException ? mapped.message : '操作失败，请稍后重试';
  }

  @override
  void onClose() {
    _downloadCancel.cancel();
    _dio.close(force: true);
    super.onClose();
  }
}
