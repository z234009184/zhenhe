import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../app_session.dart';
import '../controllers/vip_controller.dart';

class VipView extends GetView<VipController> {
  const VipView({super.key});

  static const _gold = Color(0xFFFFC857);
  static const _goldDeep = Color(0xFFFF9F1C);
  static const _dark = Color(0xFF0D0F18);
  static const _card = Color(0xFF171A26);
  static const _cardLight = Color(0xFF222637);
  static const _text = Color(0xFFF8F1D8);
  static const _muted = Color(0xFFB8B3A4);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _dark,
      body: Obx(() {
        if (controller.isLoading.value) {
          return const Center(child: CupertinoActivityIndicator(color: _gold));
        }

        if (controller.shouldCloseForPublicHidden.value) {
          return const SizedBox.shrink();
        }

        return Stack(
          children: [
            _buildBackground(),
            SafeArea(
              bottom: false,
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(child: _buildTopBar()),
                  SliverToBoxAdapter(child: _buildHeroSection()),
                  SliverToBoxAdapter(child: _buildStatusCard()),
                  SliverToBoxAdapter(child: _buildBenefitSection()),
                  if (controller.showPurchaseFlow)
                    SliverToBoxAdapter(child: _buildPriceCard()),
                  const SliverToBoxAdapter(child: SizedBox(height: 120)),
                ],
              ),
            ),
            if (controller.showPurchaseFlow) _buildBottomAction(context),
          ],
        );
      }),
    );
  }

  Widget _buildBackground() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF151019), Color(0xFF0D0F18), Color(0xFF080A10)],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            top: -120,
            right: -80,
            child: _buildGlow(260, _gold.withValues(alpha: 0.18)),
          ),
          Positioned(
            top: 180,
            left: -120,
            child: _buildGlow(
              240,
              const Color(0xFFFF7A00).withValues(alpha: 0.12),
            ),
          ),
          Positioned(
            bottom: -100,
            right: -100,
            child: _buildGlow(
              260,
              const Color(0xFF7856FF).withValues(alpha: 0.10),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGlow(double size, Color color) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
        boxShadow: [BoxShadow(color: color, blurRadius: 80, spreadRadius: 35)],
      ),
    );
  }

  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Row(
        children: [
          CupertinoButton(
            minimumSize: const Size(40, 40),
            padding: EdgeInsets.zero,
            borderRadius: BorderRadius.circular(20),
            color: Colors.white.withValues(alpha: 0.08),
            onPressed: Get.back,
            child: const Icon(
              CupertinoIcons.chevron_left,
              color: _text,
              size: 20,
            ),
          ),
          const Expanded(
            child: Text(
              'VIP 会员中心',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _text,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 40),
        ],
      ),
    );
  }

  Widget _buildHeroSection() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 18, 16, 14),
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF3A2A12), Color(0xFF1B1A21), Color(0xFF10131E)],
        ),
        border: Border.all(color: _gold.withValues(alpha: 0.35), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: _gold.withValues(alpha: 0.12),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(colors: [_gold, _goldDeep]),
                  boxShadow: [
                    BoxShadow(
                      color: _gold.withValues(alpha: 0.35),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: const Icon(
                  CupertinoIcons.star_fill,
                  color: Colors.white,
                  size: 30,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '蛋蛋不语 VIP',
                      style: TextStyle(
                        color: _text,
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '智能选源 / 音乐模式 / 工具箱 / TV 版支持',
                      style: TextStyle(
                        color: _muted.withValues(alpha: 0.95),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (controller.showPurchaseFlow) ...[
                Text(
                  '¥${controller.price}',
                  style: TextStyle(
                    color: _gold,
                    fontSize: 42,
                    fontWeight: FontWeight.w900,
                    height: 1,
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.only(left: 4, bottom: 5),
                  child: Text(
                    '/ 月',
                    style: TextStyle(color: _muted, fontSize: 16),
                  ),
                ),
              ] else
                const Text(
                  '当前权益',
                  style: TextStyle(
                    color: _gold,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              const Spacer(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _buildSmallPill(app.isVipUser.value ? '已开通' : '月付会员'),
                ],
              ),
            ],
          ),
          if (controller.showPurchaseFlow) ...[
            const SizedBox(height: 10),
            Text(
              '每天不到 ${controller.dailyPrice} 元，适合希望少试源、常追剧，也会用到音乐和工具功能的用户。',
              style: TextStyle(
                color: _muted.withValues(alpha: 0.95),
                fontSize: 13,
                height: 1.45,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSmallPill(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: _gold.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: _gold.withValues(alpha: 0.35)),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: _gold,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildStatusCard() {
    final isVip = app.isVipUser.value;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _card.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isVip
              ? _gold.withValues(alpha: 0.35)
              : Colors.white.withValues(alpha: 0.08),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: (isVip ? _gold : Colors.white).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              isVip
                  ? CupertinoIcons.checkmark_seal_fill
                  : CupertinoIcons.lock_fill,
              color: isVip ? _gold : _muted,
              size: 23,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isVip ? '当前身份：VIP 会员' : '当前身份：免费用户',
                  style: const TextStyle(
                    color: _text,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  isVip
                      ? controller.vipExpireText.value
                      : '开通后获得智能选源、音乐模式和工具箱体验',
                  style: const TextStyle(
                    color: _muted,
                    fontSize: 13,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBenefitSection() {
    final benefits = [
      _Benefit(
        CupertinoIcons.sparkles,
        '智能选源',
        '结合响应速度、剧集完整度和失败记录，优先推荐更省心的播放源',
      ),
      _Benefit(
        CupertinoIcons.arrow_2_squarepath,
        '异常源自动避开',
        '播放异常时尽量自动切到备用源，并保留当前集数和进度',
      ),
      _Benefit(CupertinoIcons.music_note_2, '音乐模式', '影视和音乐一键切换，适合日常后台听歌'),
      _Benefit(CupertinoIcons.tv, '优先播放源', '优先展示可用性更好的会员源，减少手动试源成本'),
      _Benefit(
        CupertinoIcons.arrow_2_circlepath,
        '资源刷新优化',
        '会员资源刷新更积极，尽量减少资源失效后的等待',
      ),
      _Benefit(CupertinoIcons.chart_bar_alt_fill, '观影分析', '整理观影时长、类型偏好和追剧记录'),
      _Benefit(
        CupertinoIcons.star_circle_fill,
        '专属身份标识',
        '金色昵称、VIP 勋章和更醒目的头像边框',
      ),
      _Benefit(
        CupertinoIcons.square_grid_2x2_fill,
        '影视工具箱完整版',
        '开放更多实用工具，后续优先补充高频影视辅助能力',
      ),
      _Benefit(CupertinoIcons.tv, '蛋蛋不语 TV 版', '提供 TV 版本下载、使用说明和持续维护'),
    ];

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'VIP 专属权益',
            style: TextStyle(
              color: _text,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            '权益围绕更稳定、更省心的日常使用体验设计。',
            style: TextStyle(color: _muted, fontSize: 13),
          ),
          const SizedBox(height: 14),
          ...benefits.map(_buildBenefitCard),
        ],
      ),
    );
  }

  Widget _buildBenefitCard(_Benefit benefit) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: _card.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  _gold.withValues(alpha: 0.22),
                  _goldDeep.withValues(alpha: 0.12),
                ],
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(benefit.icon, color: _gold, size: 22),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  benefit.title,
                  style: const TextStyle(
                    color: _text,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  benefit.description,
                  style: const TextStyle(
                    color: _muted,
                    fontSize: 13,
                    height: 1.42,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const Icon(
            CupertinoIcons.checkmark_alt_circle_fill,
            color: _gold,
            size: 20,
          ),
        ],
      ),
    );
  }

  Widget _buildPriceCard() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _cardLight.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _gold.withValues(alpha: 0.22)),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '开通说明',
            style: TextStyle(
              color: _text,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: 10),
          Text(
            '当前版本采用二维码收款，支付后请耐心等待人工开通。管理员会在固定时间统一处理 VIP 状态。',
            style: TextStyle(color: _muted, fontSize: 13, height: 1.55),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomAction(BuildContext context) {
    final bottom = MediaQuery.of(context).padding.bottom;
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: Container(
        padding: EdgeInsets.fromLTRB(16, 12, 16, bottom + 12),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              _dark.withValues(alpha: 0.0),
              _dark.withValues(alpha: 0.92),
              _dark,
            ],
          ),
        ),
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: _card.withValues(alpha: 0.96),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: _gold.withValues(alpha: 0.2)),
          ),
          child: CupertinoButton(
            padding: const EdgeInsets.symmetric(vertical: 15),
            color: _gold,
            borderRadius: BorderRadius.circular(18),
            onPressed: controller.onTapOpenVip,
            child: Text(
              app.isVipUser.value ? '续费 VIP' : '立即开通 ¥${controller.price}/月',
              style: const TextStyle(
                color: Color(0xFF211400),
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Benefit {
  final IconData icon;
  final String title;
  final String description;

  const _Benefit(this.icon, this.title, this.description);
}
