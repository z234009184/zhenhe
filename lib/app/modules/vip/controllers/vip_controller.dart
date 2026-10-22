import 'package:zhenhe/app/design/colors/app_colors.dart';
import 'dart:io';

import 'package:zhenhe/app/services/vip_service.dart';
import 'package:zhenhe/app_session.dart';
import 'package:dio/dio.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher_string.dart';

import '../../../utils/toast_util.dart';
import '../../../routes/app_pages.dart';

class VipController extends GetxController {
  static const Color _dark = Color(0xFF10131E);
  static const Color _darkCard = Color(0xFF1A1E2C);
  static const Color _gold = Color(0xFFFFA500);

  final VipService vipService = Get.find<VipService>();

  final RxBool isLoading = true.obs;
  final RxBool shouldCloseForPublicHidden = false.obs;
  final RxBool isRefreshingPaymentStatus = false.obs;
  final RxString vipExpireText = '未开通'.obs;

  /// 每月 VIP 价格（从数据库 app_config.vip_price_monthly 获取）
  String get price => app.config?.vipPriceMonthly ?? '9';

  bool get isReadOnlyVip =>
      app.isVipUser.value && !vipService.isVipPublicEnabled;

  bool get showPurchaseFlow => vipService.isVipPublicEnabled;

  /// 每日价格估算
  String get dailyPrice {
    final monthly = int.tryParse(price) ?? 9;
    return (monthly / 30).toStringAsFixed(1);
  }

  @override
  void onInit() {
    super.onInit();
    loadStatus();
  }

  Future<void> loadStatus() async {
    isLoading.value = true;
    try {
      await Future.wait<void>([
        _refreshVipStatus(showPrompt: false),
        vipService.refreshVipPublicAccess(force: true),
      ]);
      shouldCloseForPublicHidden.value =
          !vipService.showVipCenterEntry && !app.isVipUser.value;
      if (shouldCloseForPublicHidden.value) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (isClosed || !shouldCloseForPublicHidden.value) return;
          if (Get.previousRoute.isNotEmpty && Get.previousRoute != Routes.VIP) {
            Get.back<void>();
          } else {
            Get.offAllNamed(Routes.ROOT);
          }
        });
      }
    } catch (e) {
      vipExpireText.value = '加载失败';
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> refreshPaymentStatus() async {
    if (isRefreshingPaymentStatus.value) return;

    isRefreshingPaymentStatus.value = true;
    try {
      final isVip = await _refreshVipStatus(showPrompt: true);
      if (isVip) {
        ToastUtil.show('VIP 已开通，欢迎回来');
        if (Get.isBottomSheetOpen == true) {
          Get.back<void>();
        }
      } else {
        ToastUtil.show('暂未查询到 VIP 状态，请稍后再刷新');
      }
    } catch (e) {
      ToastUtil.show('刷新失败，请稍后重试');
    } finally {
      isRefreshingPaymentStatus.value = false;
    }
  }

  Future<bool> _refreshVipStatus({required bool showPrompt}) async {
    await vipService.refreshVipStatusIfNeeded(
      force: true,
      showPrompt: showPrompt,
    );

    if (!app.isVipUser.value) {
      vipExpireText.value = '未开通';
      return false;
    }

    final profile = await app.getProfile();
    final expireAtStr = profile?.vipExpireAt;
    final expireAt = expireAtStr == null
        ? null
        : DateTime.tryParse(expireAtStr);
    if (expireAt != null) {
      final days = expireAt.difference(DateTime.now()).inDays;
      vipExpireText.value =
          '有效期至 ${expireAt.toString().substring(0, 10)}（剩余 $days 天）';
    } else {
      vipExpireText.value = '已开通';
    }
    return true;
  }

  Future<void> onTapOpenVip() async {
    HapticFeedback.mediumImpact();
    await vipService.refreshVipPublicAccess(force: true);
    if (!showPurchaseFlow) return;
    _showImportantNotice();
  }

  void _showImportantNotice() {
    Get.dialog(
      Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
        child: Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: _darkCard,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: _gold.withValues(alpha: 0.25)),
            boxShadow: [
              BoxShadow(
                color: _dark.withValues(alpha: 0.45),
                blurRadius: 30,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '请慎重开通 VIP',
                style: TextStyle(
                  color: CupertinoColors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'VIP 为自愿支持性质，用于平衡服务器、资源维护和开发支出，不以盈利为目的。\n\n'
                '开通后需要人工核对收款并手动开通，请耐心等待固定时间处理。\n\n'
                '如果你是学生、未成年人，或对 $price 元/月费用比较在意，请不要开通付费。请优先保证自己的生活和学习支出。\n\n'
                '请尊重影视版权，条件允许时建议使用正版平台。本平台仅为测试使用！\n\n'
                '如有疑问请先和我好好沟通，不要冲动投诉或举报，谢谢理解。',
                textAlign: TextAlign.left,
                style: TextStyle(
                  color: Color(0xFFD7D2C8),
                  fontSize: 14,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: CupertinoButton(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      color: CupertinoColors.systemGrey.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(14),
                      onPressed: Get.back,
                      child: const Text(
                        '取消',
                        style: TextStyle(color: CupertinoColors.white),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: CupertinoButton(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      color: _gold,
                      borderRadius: BorderRadius.circular(14),
                      onPressed: () async {
                        Get.back();
                        await vipService.refreshVipPublicAccess(force: true);
                        if (!showPurchaseFlow) return;
                        await app.fetchConfig();
                        await vipService.refreshVipPublicAccess(force: true);
                        if (!showPurchaseFlow) return;
                        _showPaymentSheet();
                      },
                      child: const Text(
                        '我已了解',
                        style: TextStyle(
                          color: Color(0xFF211400),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      barrierDismissible: false,
    );
  }

  void _showPaymentSheet() {
    if (!showPurchaseFlow) return;
    final wxQrcode = app.config?.vipQrcodeWx;
    final sqbQrcode = app.config?.vipQrcodeSqb;
    final sqbLink = app.config?.vipQrcodeSqbLink;
    final payType = app.config?.vipPayType ?? 0;
    final price = app.config?.vipPriceMonthly ?? '9';

    final isSqb = payType == 0;
    final qrcode = isSqb ? sqbQrcode : wxQrcode;

    Get.bottomSheet(
      _buildPaymentSheet(
        qrcode: qrcode,
        price: price,
        isSqb: isSqb,
        sqbLink: sqbLink,
      ),
      isScrollControlled: true,
      isDismissible: true,
      enableDrag: true,
      backgroundColor: AppColors.secondary,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    );
  }

  Widget _buildPaymentSheet({
    required String? qrcode,
    required String price,
    required bool isSqb,
    required String? sqbLink,
  }) {
    final email = app.getCurrentUserEmail(fallback: '未获取到邮箱，请先登录');

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: Get.height * 0.88),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: CupertinoColors.systemGrey3,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Semantics(
                      button: true,
                      label: '关闭开通 VIP 会员弹窗',
                      child: CupertinoButton(
                        minimumSize: const Size(40, 40),
                        padding: EdgeInsets.zero,
                        borderRadius: BorderRadius.circular(20),
                        color: CupertinoColors.systemGrey5,
                        onPressed: () => Get.back<void>(),
                        child: const Icon(
                          CupertinoIcons.xmark,
                          size: 18,
                          color: CupertinoColors.secondaryLabel,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                '开通 VIP 会员',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                '¥$price.00 / 月',
                style: const TextStyle(
                  fontSize: 36,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFFFFA500),
                ),
              ),
              const SizedBox(height: 18),
              _buildQrcodeArea(qrcode, email, isSqb: isSqb),
              if (!isSqb && qrcode != null && qrcode.isNotEmpty) ...[
                const SizedBox(height: 12),
                _buildSaveQrcodeButton(qrcode),
              ],
              const SizedBox(height: 12),
              Text(
                isSqb
                    ? '收钱吧收款码：可扫码支付，也可点击底部按钮打开外部支付链接'
                    : GetPlatform.isMobile
                    ? '点击底部按钮会复制邮箱并打开微信扫一扫'
                    : '请使用手机微信扫描上方二维码完成支付',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  color: CupertinoColors.systemGrey,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: CupertinoColors.systemGrey6,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    _buildInfoRow(
                      CupertinoIcons.clock,
                      '开通时间：每天 10:00 / 16:00 / 22:00',
                    ),
                    const SizedBox(height: 8),
                    _buildInfoRow(CupertinoIcons.mail, '支付备注请填写邮箱：$email'),
                    const SizedBox(height: 8),
                    _buildInfoRow(
                      CupertinoIcons.chat_bubble_text,
                      '客服：搜索公众号「蛋蛋不语」',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              _buildPrimaryButton(email: email, isSqb: isSqb, sqbLink: sqbLink),
              const SizedBox(height: 8),
              _buildRefreshPaymentStatusButton(),
              const SizedBox(height: 4),
              CupertinoButton(
                padding: const EdgeInsets.symmetric(
                  vertical: 8,
                  horizontal: 12,
                ),
                onPressed: _notifyDeveloper,
                child: const Text(
                  '我已支付完成，请快速开通',
                  style: TextStyle(
                    fontSize: 14,
                    color: CupertinoColors.activeBlue,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRefreshPaymentStatusButton() {
    return Obx(() {
      final isRefreshing = isRefreshingPaymentStatus.value;
      return CupertinoButton(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        color: CupertinoColors.systemGrey6,
        borderRadius: BorderRadius.circular(14),
        onPressed: isRefreshing ? null : refreshPaymentStatus,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (isRefreshing) ...[
              const CupertinoActivityIndicator(radius: 9),
              const SizedBox(width: 8),
            ] else ...[
              const Icon(
                CupertinoIcons.arrow_clockwise,
                size: 16,
                color: CupertinoColors.activeBlue,
              ),
              const SizedBox(width: 6),
            ],
            Text(
              isRefreshing ? '正在刷新会员状态...' : '我已支付，刷新会员状态',
              style: const TextStyle(
                fontSize: 14,
                color: CupertinoColors.activeBlue,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget _buildQrcodeArea(String? qrcode, String email, {required bool isSqb}) {
    if (qrcode == null || qrcode.isEmpty) {
      return Container(
        width: 220,
        height: 220,
        decoration: BoxDecoration(
          color: CupertinoColors.systemGrey5,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Center(
          child: Icon(
            CupertinoIcons.qrcode_viewfinder,
            size: 80,
            color: CupertinoColors.systemGrey2,
          ),
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 228,
            height: 228,
            color: CupertinoColors.white,
            padding: const EdgeInsets.all(4),
            child: Image.network(
              qrcode,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) =>
                  const Center(child: Text('收款码加载失败')),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPrimaryButton({
    required String email,
    required bool isSqb,
    required String? sqbLink,
  }) {
    return GestureDetector(
      onTap: () async {
        await vipService.refreshVipPublicAccess(force: true);
        if (!showPurchaseFlow) {
          if (Get.isBottomSheetOpen == true) Get.back<void>();
          return;
        }
        HapticFeedback.lightImpact();
        await Clipboard.setData(ClipboardData(text: email));
        ToastUtil.show('已复制邮箱，即将跳转支付，请稍候...');
        await Future.delayed(const Duration(seconds: 2));
        if (isSqb) {
          _openSqbLink(sqbLink);
        } else {
          _openWechatScan();
        }
      },
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(minHeight: 54),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        decoration: BoxDecoration(
          color: const Color(0xFFFFA500),
          borderRadius: BorderRadius.circular(27),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFFFA500).withValues(alpha: 0.28),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: const Text(
          '确定开通',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 17,
            height: 1.2,
            fontWeight: FontWeight.bold,
            color: CupertinoColors.white,
          ),
        ),
      ),
    );
  }

  Future<void> _openWechatScan() async {
    try {
      if (!GetPlatform.isMobile) {
        ToastUtil.show('请使用手机微信扫描上方二维码完成支付');
        return;
      }
      final ok = await launchUrlString('weixin://scanqrcode');
      if (!ok) {
        await launchUrlString('weixin://');
      }
    } catch (e) {
      ToastUtil.show('无法打开微信，请手动扫码');
    }
  }

  Future<void> _openSqbLink(String? link) async {
    if (link == null || link.trim().isEmpty) {
      ToastUtil.show('支付链接暂未配置，请扫码支付或联系客服');
      return;
    }
    try {
      final ok = await launchUrlString(
        link.trim(),
        mode: LaunchMode.externalApplication,
      );
      if (!ok) {
        ToastUtil.show('无法打开支付链接，请扫码支付');
      }
    } catch (e) {
      ToastUtil.show('无法打开支付链接，请扫码支付');
    }
  }

  void _notifyDeveloper() {
    showCupertinoDialog<void>(
      context: Get.context!,
      builder: (_) => CupertinoAlertDialog(
        title: const Text('已通知开发者'),
        content: const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text(
            '已告知开发者为您开通 VIP，请耐心等待。\n\n'
            '开通时间：每天 10:00 / 16:00 / 22:00\n'
            '最快 5 分钟内，最慢不超过 8 小时。',
          ),
        ),
        actions: [
          CupertinoDialogAction(
            child: const Text('好的'),
            onPressed: () => Get.back<void>(),
          ),
        ],
      ),
    );
  }

  Widget _buildSaveQrcodeButton(String url) {
    return CupertinoButton(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
      color: CupertinoColors.systemGrey6,
      borderRadius: BorderRadius.circular(14),
      onPressed: () => _saveQrcode(url),
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            CupertinoIcons.square_arrow_down,
            size: 16,
            color: CupertinoColors.activeBlue,
          ),
          SizedBox(width: 6),
          Text(
            '保存二维码',
            style: TextStyle(fontSize: 14, color: CupertinoColors.activeBlue),
          ),
        ],
      ),
    );
  }

  Future<void> _saveQrcode(String url) async {
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/danbo_vip_qrcode.png');
      await Dio().download(url, file.path);
      await SharePlus.instance.share(
        ShareParams(files: [XFile(file.path)], text: '蛋蛋不语 VIP 收款二维码'),
      );
      ToastUtil.show('已打开保存/分享面板');
    } catch (e) {
      ToastUtil.show('二维码保存失败，请长按图片或联系客服');
    }
  }

  Widget _buildInfoRow(IconData icon, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: CupertinoColors.systemGrey),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 13,
              color: CupertinoColors.systemGrey,
              height: 1.35,
            ),
          ),
        ),
      ],
    );
  }
}
