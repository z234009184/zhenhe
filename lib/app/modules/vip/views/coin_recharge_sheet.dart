import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:zhenhe/app/data/coin/coin_models.dart';
import 'package:zhenhe/app/design/colors/app_colors.dart';
import 'package:zhenhe/app/design/components/zh_button.dart';
import 'package:zhenhe/app/design/components/zh_empty_state.dart';
import 'package:zhenhe/app/design/components/zh_segmented.dart';
import 'package:zhenhe/app/design/tokens/zh_colors.dart';
import 'package:zhenhe/app/design/tokens/zh_metrics.dart';
import 'package:zhenhe/app/design/tokens/zh_typography.dart';
import 'package:zhenhe/app_session.dart';

import '../controllers/vip_controller.dart';

class CoinRechargeSheet extends StatefulWidget {
  const CoinRechargeSheet({
    super.key,
    required this.controller,
    required this.package,
    required this.email,
    required this.userId,
  });
  final VipController controller;
  final CoinPackage package;
  final String email;
  final String userId;

  @override
  State<CoinRechargeSheet> createState() => _CoinRechargeSheetState();
}

class _CoinRechargeSheetState extends State<CoinRechargeSheet> {
  String? _selected;

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    final config = app.config;
    final channels = <String, String>{
      if (config?.vipQrcodeWx?.trim().isNotEmpty == true)
        '微信': config!.vipQrcodeWx!.trim(),
      if (config?.vipQrcodeAli?.trim().isNotEmpty == true)
        '支付宝': config!.vipQrcodeAli!.trim(),
      if (config?.vipQrcodeSqb?.trim().isNotEmpty == true)
        '收钱吧': config!.vipQrcodeSqb!.trim(),
    };
    final selected = channels.containsKey(_selected)
        ? _selected
        : channels.keys.firstOrNull;
    final url = channels[selected];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${widget.package.name} · ${widget.package.priceText}',
          style: ZhTypography.headline(c),
        ),
        const SizedBox(height: ZhSpace.lg),
        if (channels.length > 1)
          ZhSegmented<String>(
            segments: channels.keys.map((name) => (name, name)).toList(),
            selected: selected!,
            onChanged: (value) {
              if (mounted && !widget.controller.isClosed) {
                setState(() => _selected = value);
              }
            },
          ),
        if (url == null)
          const ZhEmptyState(title: '收款码暂未配置')
        else ...[
          const SizedBox(height: ZhSpace.md),
          // 二维码使用固定白底；身份水印放在码的边缘，保留扫码识别区域。
          ColoredBox(
            color: AppColors.white,
            child: Column(
              children: [
                AspectRatio(
                  aspectRatio: 1,
                  child: Padding(
                    padding: const EdgeInsets.all(ZhSpace.lg),
                    child: Image.network(
                      url,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => Text(
                        '收款码加载失败',
                        style: ZhTypography.body(ZhColors.light),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(ZhSpace.sm),
                  child: Text(
                    '帧盒文音 · 仅限本人充值\n${widget.email} · ${widget.userId}',
                    textAlign: TextAlign.center,
                    style: ZhTypography.caption(ZhColors.light),
                  ),
                ),
              ],
            ),
          ),
          Obx(
            () => ZhButton(
              label: '保存收款码',
              variant: ZhButtonVariant.secondary,
              loading: widget.controller.savingQrcode.value,
              onPressed: () => widget.controller.saveQrcode(url),
            ),
          ),
          if (selected == '微信' || selected == '收钱吧')
            ZhButton(
              label: selected == '微信' ? '微信扫码' : '打开收钱吧支付链接',
              onPressed: () => widget.controller.openPayment(
                selected!,
                widget.email,
                config?.vipQrcodeSqbLink,
              ),
            ),
        ],
        const SizedBox(height: ZhSpace.lg),
        Text('付款后请联系管理员入账，并提供你的账号邮箱', style: ZhTypography.body(c)),
        SelectableText(widget.email, style: ZhTypography.callout(c)),
        SelectableText(
          '用户 ID：${widget.userId}',
          style: ZhTypography.callout(c),
        ),
        const SizedBox(height: ZhSpace.md),
        ZhButton(
          label: '联系管理员',
          variant: ZhButtonVariant.secondary,
          onPressed: widget.controller.contactDeveloper,
        ),
        ZhButton(
          label: '刷新金币余额',
          variant: ZhButtonVariant.text,
          onPressed: widget.controller.loadCatalog,
        ),
        ZhButton(
          label: '关闭',
          variant: ZhButtonVariant.text,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}
