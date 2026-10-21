import 'package:flutter/material.dart';

import '../../../design/colors/app_colors.dart';
import 'profile_ambient_backdrop.dart';

/// 沉浸式个人资料头部。
class ProfileHeroSection extends StatelessWidget {
  const ProfileHeroSection({
    super.key,
    required this.avatar,
    required this.userName,
    required this.description,
    required this.isVip,
    required this.isLoading,
    required this.isContributor,
    required this.vipStatusText,
    required this.onAvatarTap,
    required this.onVipTap,
    required this.onContributorTap,
    this.showVipStatus = true,
    this.enableVipTap = true,
  });

  final Widget avatar;
  final String userName;
  final String description;
  final bool isVip;
  final bool isLoading;
  final bool isContributor;
  final String? vipStatusText;
  final VoidCallback onAvatarTap;
  final VoidCallback onVipTap;
  final VoidCallback onContributorTap;
  final bool showVipStatus;
  final bool enableVipTap;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return Stack(
      fit: StackFit.expand,
      children: [
        const ProfileAmbientBackdrop(hero: true),
        Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 84, 18, 20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 840),
              child: SizedBox(
                width: double.infinity,
                child: AnimatedSwitcher(
                  duration: reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 380),
                  child: isLoading
                      ? const _ProfileHeroLoading(key: ValueKey('loading'))
                      : LayoutBuilder(
                          key: const ValueKey('content'),
                          builder: (context, constraints) {
                            return _ProfileHeroContent(
                              avatar: avatar,
                              userName: userName,
                              description: description,
                              isVip: isVip,
                              isContributor: isContributor,
                              vipStatusText: vipStatusText,
                              compact: constraints.maxWidth < 360,
                              onAvatarTap: onAvatarTap,
                              onVipTap: onVipTap,
                              onContributorTap: onContributorTap,
                              showVipStatus: showVipStatus,
                              enableVipTap: enableVipTap,
                            );
                          },
                        ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ProfileHeroContent extends StatelessWidget {
  const _ProfileHeroContent({
    required this.avatar,
    required this.userName,
    required this.description,
    required this.isVip,
    required this.isContributor,
    required this.vipStatusText,
    required this.compact,
    required this.onAvatarTap,
    required this.onVipTap,
    required this.onContributorTap,
    required this.showVipStatus,
    required this.enableVipTap,
  });

  final Widget avatar;
  final String userName;
  final String description;
  final bool isVip;
  final bool isContributor;
  final String? vipStatusText;
  final bool compact;
  final VoidCallback onAvatarTap;
  final VoidCallback onVipTap;
  final VoidCallback onContributorTap;
  final bool showVipStatus;
  final bool enableVipTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final avatarSize = compact ? 70.0 : 82.0;
    final resolvedDescription = description.trim().isEmpty
        ? '暂无个人简介'
        : description.trim();
    final primaryForeground = isDark ? Colors.white : AppColors.textPrimary;
    final secondaryForeground = isDark
        ? Colors.white.withValues(alpha: 0.7)
        : AppColors.textSecondary;
    final tertiaryForeground = isDark
        ? Colors.white.withValues(alpha: 0.54)
        : AppColors.textTertiary;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Semantics(
              button: true,
              label: '查看头像',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onAvatarTap,
                child: Container(
                  width: avatarSize,
                  height: avatarSize,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: isVip
                          ? const [Color(0xFFFFE175), Color(0xFFFF9B3D)]
                          : [
                              Colors.white.withValues(alpha: 0.95),
                              AppColors.primary.withValues(alpha: 0.78),
                            ],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.28),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: ClipOval(child: avatar),
                ),
              ),
            ),
            if (isContributor)
              Positioned(
                bottom: -8,
                child: Semantics(
                  container: true,
                  button: true,
                  label: '查看贡献者说明',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onContributorTap,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF21172F),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.28),
                        ),
                      ),
                      child: const Text(
                        '贡献者',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        SizedBox(width: compact ? 12 : 17),
        Expanded(
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: enableVipTap ? onVipTap : null,
              borderRadius: BorderRadius.circular(18),
              hoverColor: primaryForeground.withValues(alpha: 0.06),
              focusColor: primaryForeground.withValues(alpha: 0.1),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  userName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: primaryForeground,
                                    fontSize: compact ? 20 : 23,
                                    height: 1.08,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.4,
                                  ),
                                ),
                              ),
                              if (isVip) ...[
                                const SizedBox(width: 7),
                                const _VipStarBadge(),
                              ],
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            resolvedDescription,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: secondaryForeground,
                              fontSize: compact ? 12 : 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          if (showVipStatus) ...[
                            const SizedBox(height: 9),
                            _VipStatusPill(
                              isVip: isVip,
                              text: isVip
                                  ? (vipStatusText ?? 'VIP 会员')
                                  : '开通 VIP 获得更省心体验',
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (enableVipTap) ...[
                      const SizedBox(width: 8),
                      Icon(
                        Icons.arrow_forward_ios_rounded,
                        color: tertiaryForeground,
                        size: 16,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _VipStarBadge extends StatelessWidget {
  const _VipStarBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFFD86F), Color(0xFFFF943D)],
        ),
        borderRadius: BorderRadius.circular(999),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.star_rounded, size: 11, color: Colors.white),
          SizedBox(width: 2),
          Text(
            'VIP',
            style: TextStyle(
              color: Colors.white,
              fontSize: 9,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _VipStatusPill extends StatelessWidget {
  const _VipStatusPill({required this.isVip, required this.text});

  final bool isVip;
  final String text;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: isVip
            ? const Color(0xFFFFB448).withValues(alpha: 0.22)
            : isDark
            ? Colors.white.withValues(alpha: 0.11)
            : AppColors.textPrimary.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: isVip
              ? const Color(0xFFFFD16D).withValues(alpha: 0.46)
              : isDark
              ? Colors.white.withValues(alpha: 0.17)
              : AppColors.textPrimary.withValues(alpha: 0.12),
        ),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: isVip
              ? isDark
                    ? const Color(0xFFFFE6AB)
                    : const Color(0xFF7A4600)
              : isDark
              ? Colors.white.withValues(alpha: 0.88)
              : AppColors.textPrimary.withValues(alpha: 0.82),
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _ProfileHeroLoading extends StatelessWidget {
  const _ProfileHeroLoading({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final placeholderColor = isDark
        ? Colors.white.withValues(alpha: 0.13)
        : AppColors.textPrimary.withValues(alpha: 0.1);

    return Row(
      children: [
        Container(
          key: const ValueKey('profile_hero_avatar_placeholder'),
          width: 82,
          height: 82,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: placeholderColor,
          ),
        ),
        const SizedBox(width: 17),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _LoadingLine(
                key: ValueKey('profile_hero_name_placeholder'),
                width: 132,
                height: 20,
              ),
              SizedBox(height: 9),
              _LoadingLine(width: 190, height: 12),
              SizedBox(height: 11),
              _LoadingLine(width: 152, height: 24),
            ],
          ),
        ),
      ],
    );
  }
}

class _LoadingLine extends StatelessWidget {
  const _LoadingLine({super.key, required this.width, required this.height});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.12)
            : AppColors.textPrimary.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(999),
      ),
    );
  }
}
