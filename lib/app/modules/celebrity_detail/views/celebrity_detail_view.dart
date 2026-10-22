import 'package:cached_network_image/cached_network_image.dart';
import 'package:zhenhe/app/common/cached_network_image_widget.dart';
import 'package:zhenhe/app/common/widgets/photo_gallery.dart';
import 'package:zhenhe/app/data/douban_movie_detail_entity.dart';
import 'package:zhenhe/app/services/douban_load_models.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/celebrity_detail_controller.dart';

class CelebrityDetailView extends GetView<CelebrityDetailController> {
  const CelebrityDetailView({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppBar(
        backgroundColor: colors.surface,
        foregroundColor: colors.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          key: const ValueKey('celebrity_back_button'),
          tooltip: '返回',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: Obx(() {
          final name =
              controller.celebrity.value?.name ?? controller.initialName;
          return Text(
            name.trim().isEmpty ? '影人详情' : name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          );
        }),
        actions: [
          Obx(() {
            if (controller.celebrity.value == null) {
              return const SizedBox.shrink();
            }
            return IconButton(
              tooltip: '刷新影人信息',
              onPressed: controller.isLoading.value ? null : controller.refresh,
              icon: controller.isLoading.value
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh_rounded),
            );
          }),
          const SizedBox(width: 4),
        ],
      ),
      body: Obx(() {
        final celebrity = controller.celebrity.value;
        final state = controller.state.value;
        if (controller.isLoading.value && celebrity == null) {
          return _buildLoading(context);
        }
        if (celebrity == null && state.phase == DoubanSectionPhase.error) {
          return _buildError(context, state.failure);
        }
        if (celebrity == null) return _buildEmpty(context);
        return _buildContent(context, celebrity, state);
      }),
    );
  }

  Widget _buildLoading(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 900;
        return SingleChildScrollView(
          padding: EdgeInsets.all(_pagePadding(constraints.maxWidth)),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1040),
              child: wide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(width: 300, child: _profileSkeleton(colors)),
                        const SizedBox(width: 18),
                        Expanded(child: _detailsSkeleton(colors)),
                      ],
                    )
                  : Column(
                      children: [
                        _profileSkeleton(colors),
                        const SizedBox(height: 16),
                        _detailsSkeleton(colors),
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }

  Widget _profileSkeleton(ColorScheme colors) {
    return Container(
      height: 340,
      padding: const EdgeInsets.all(24),
      decoration: _panelDecoration(colors),
      child: Column(
        children: [
          Container(
            width: 136,
            height: 136,
            decoration: BoxDecoration(
              color: _skeletonColor(colors),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(height: 22),
          _skeletonLine(colors, 150, 22),
          const SizedBox(height: 12),
          _skeletonLine(colors, 210, 13),
          const Spacer(),
          Text('正在加载影人信息…', style: TextStyle(color: colors.onSurfaceVariant)),
        ],
      ),
    );
  }

  Widget _detailsSkeleton(ColorScheme colors) {
    return Column(
      children: [
        for (final height in [220.0, 170.0]) ...[
          Container(height: height, decoration: _panelDecoration(colors)),
          const SizedBox(height: 16),
        ],
      ],
    );
  }

  Widget _skeletonLine(ColorScheme colors, double width, double height) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: _skeletonColor(colors),
        borderRadius: BorderRadius.circular(height / 2),
      ),
    );
  }

  Color _skeletonColor(ColorScheme colors) {
    return colors.onSurface.withValues(alpha: 0.08);
  }

  Widget _buildError(BuildContext context, DoubanFailure? failure) {
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.person_off_outlined,
                size: 58,
                color: colors.onSurfaceVariant,
              ),
              const SizedBox(height: 18),
              Text(
                '暂时无法获取影人信息',
                textAlign: TextAlign.center,
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                failure?.userMessage ??
                    (controller.errorMessage.value.isEmpty
                        ? '请稍后重试'
                        : controller.errorMessage.value),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: () =>
                    controller.loadCelebrityDetail(forceRefresh: true),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('重新加载'),
              ),
              const SizedBox(height: 6),
              TextButton.icon(
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.arrow_back_rounded),
                label: const Text('返回上一页'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmpty(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.person_search_outlined,
            size: 58,
            color: colors.onSurfaceVariant,
          ),
          const SizedBox(height: 14),
          const Text('暂无可展示的影人信息'),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () => controller.loadCelebrityDetail(forceRefresh: true),
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('重新加载'),
          ),
        ],
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    DoubanCelebrityDetailEntity celebrity,
    DoubanSectionState<DoubanCelebrityDetailEntity> state,
  ) {
    return RefreshIndicator(
      onRefresh: controller.refresh,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 900;
          final profile = _buildProfile(context, celebrity);
          final details = _buildDetails(context, celebrity);
          return SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            padding: EdgeInsets.fromLTRB(
              _pagePadding(constraints.maxWidth),
              12,
              _pagePadding(constraints.maxWidth),
              36 + MediaQuery.paddingOf(context).bottom,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1040),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (state.fromCache) _cacheBanner(context, state),
                    if (wide)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(width: 300, child: profile),
                          const SizedBox(width: 18),
                          Expanded(child: details),
                        ],
                      )
                    else
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          profile,
                          const SizedBox(height: 16),
                          details,
                        ],
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  double _pagePadding(double width) {
    if (width >= 1200) return 36;
    if (width >= 700) return 24;
    return 14;
  }

  Widget _cacheBanner(
    BuildContext context,
    DoubanSectionState<DoubanCelebrityDetailEntity> state,
  ) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
      decoration: BoxDecoration(
        color: colors.tertiaryContainer.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(
            state.isStale ? Icons.cloud_off_outlined : Icons.cached_rounded,
            size: 17,
            color: colors.onTertiaryContainer,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              state.isStale
                  ? '${state.failure?.userMessage ?? '网络暂不可用'}，当前展示缓存内容'
                  : '当前展示已缓存的豆瓣影人信息',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: colors.onTertiaryContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfile(
    BuildContext context,
    DoubanCelebrityDetailEntity celebrity,
  ) {
    final colors = Theme.of(context).colorScheme;
    final avatar = celebrity.avatar?.trim().isNotEmpty == true
        ? celebrity.avatar!
        : controller.initialAvatar;
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 28, 22, 22),
      decoration: _panelDecoration(colors),
      child: Column(
        children: [
          _avatar(context, avatar, 136),
          const SizedBox(height: 18),
          Text(
            celebrity.name?.trim().isNotEmpty == true
                ? celebrity.name!
                : '未知影人',
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          if (celebrity.nameEn?.trim().isNotEmpty == true) ...[
            const SizedBox(height: 4),
            Text(
              celebrity.nameEn!,
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
            ),
          ],
          const SizedBox(height: 18),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 7,
            runSpacing: 7,
            children: [
              _chip(context, Icons.verified_outlined, '豆瓣'),
              if (celebrity.profession?.trim().isNotEmpty == true)
                _chip(
                  context,
                  Icons.work_outline_rounded,
                  celebrity.profession!,
                ),
              if (celebrity.birthPlace?.trim().isNotEmpty == true)
                _chip(
                  context,
                  Icons.location_on_outlined,
                  celebrity.birthPlace!,
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _avatar(BuildContext context, String url, double size) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        shape: BoxShape.circle,
        border: Border.all(
          color: colors.primary.withValues(alpha: 0.28),
          width: 3,
        ),
        boxShadow: [
          BoxShadow(
            color: colors.shadow.withValues(alpha: 0.12),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: url.isEmpty
          ? Icon(
              Icons.person_outline_rounded,
              size: 54,
              color: colors.onSurfaceVariant,
            )
          : CachedNetworkImage(
              imageUrl: url,
              httpHeaders: CachedNetworkImageWidget.headersForUrl(url),
              fit: BoxFit.cover,
              placeholder: (_, _) =>
                  Container(color: colors.surfaceContainerHighest),
              errorWidget: (_, _, _) => Icon(
                Icons.person_outline_rounded,
                size: 54,
                color: colors.onSurfaceVariant,
              ),
            ),
    );
  }

  Widget _chip(BuildContext context, IconData icon, String label) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      constraints: const BoxConstraints(maxWidth: 250),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: colors.primary),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetails(
    BuildContext context,
    DoubanCelebrityDetailEntity celebrity,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_hasBasicInfo(celebrity)) _basicInfo(context, celebrity),
        if (celebrity.summary?.trim().isNotEmpty == true) ...[
          if (_hasBasicInfo(celebrity)) const SizedBox(height: 16),
          _section(
            context,
            icon: Icons.notes_rounded,
            title: '人物简介',
            child: SelectableText(
              celebrity.summary!.trim(),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                height: 1.8,
              ),
            ),
          ),
        ],
        if (celebrity.photos?.isNotEmpty == true) ...[
          const SizedBox(height: 16),
          _photos(context, celebrity.photos!),
        ],
        if (celebrity.cooperators?.isNotEmpty == true) ...[
          const SizedBox(height: 16),
          _cooperators(context, celebrity.cooperators!),
        ],
      ],
    );
  }

  bool _hasBasicInfo(DoubanCelebrityDetailEntity celebrity) {
    return [
          celebrity.gender,
          celebrity.birthDate,
          celebrity.birthPlace,
          celebrity.constellation,
          celebrity.profession,
          celebrity.imdb,
        ].any((value) => value?.trim().isNotEmpty == true) ||
        celebrity.aka?.isNotEmpty == true ||
        celebrity.akaEn?.isNotEmpty == true;
  }

  Widget _basicInfo(
    BuildContext context,
    DoubanCelebrityDetailEntity celebrity,
  ) {
    final items = <(String, String)>[
      if (celebrity.gender?.trim().isNotEmpty == true)
        ('性别', celebrity.gender!),
      if (celebrity.birthDate?.trim().isNotEmpty == true)
        ('出生日期', celebrity.birthDate!),
      if (celebrity.birthPlace?.trim().isNotEmpty == true)
        ('出生地', celebrity.birthPlace!),
      if (celebrity.constellation?.trim().isNotEmpty == true)
        ('星座', celebrity.constellation!),
      if (celebrity.profession?.trim().isNotEmpty == true)
        ('职业', celebrity.profession!),
      if (celebrity.aka?.isNotEmpty == true)
        ('更多中文名', celebrity.aka!.join(' / ')),
      if (celebrity.akaEn?.isNotEmpty == true)
        ('更多外文名', celebrity.akaEn!.join(' / ')),
      if (celebrity.imdb?.trim().isNotEmpty == true) ('IMDb', celebrity.imdb!),
    ];
    return _section(
      context,
      icon: Icons.account_circle_outlined,
      title: '个人资料',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 620 ? 2 : 1;
          final itemWidth =
              (constraints.maxWidth - (columns - 1) * 22) / columns;
          return Wrap(
            spacing: 22,
            runSpacing: 16,
            children: [
              for (final item in items)
                SizedBox(
                  width: itemWidth,
                  child: _infoItem(context, item.$1, item.$2),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _infoItem(BuildContext context, String label, String value) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(
            context,
          ).textTheme.labelMedium?.copyWith(color: colors.onSurfaceVariant),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  Widget _photos(BuildContext context, List<String> photos) {
    return _section(
      context,
      icon: Icons.photo_library_outlined,
      title: '人物图片',
      count: photos.length,
      child: SizedBox(
        height: 150,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          itemCount: photos.length,
          separatorBuilder: (_, _) => const SizedBox(width: 10),
          itemBuilder: (context, index) {
            return SizedBox(
              width: 215,
              child: InkWell(
                onTap: () {
                  Get.to(
                    () => PhotoGalleryView(photos: photos, initialIndex: index),
                    fullscreenDialog: true,
                    transition: Transition.fadeIn,
                  );
                },
                borderRadius: BorderRadius.circular(12),
                child: _networkImage(
                  context,
                  photos[index],
                  icon: Icons.photo_outlined,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _cooperators(
    BuildContext context,
    List<DoubanCelebritySimple> people,
  ) {
    return _section(
      context,
      icon: Icons.groups_2_outlined,
      title: '合作影人',
      count: people.length,
      child: SizedBox(
        height: 164,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          itemCount: people.length,
          separatorBuilder: (_, _) => const SizedBox(width: 12),
          itemBuilder: (context, index) {
            final person = people[index];
            return SizedBox(
              width: 104,
              child: InkWell(
                onTap: () => controller.navigateToCelebrityDetail(
                  person.id ?? '',
                  person.name ?? '',
                  avatar: person.avatar,
                ),
                borderRadius: BorderRadius.circular(12),
                child: Column(
                  children: [
                    SizedBox(
                      width: 104,
                      height: 116,
                      child: _networkImage(
                        context,
                        person.avatar,
                        icon: Icons.person_outline_rounded,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      person.name?.trim().isNotEmpty == true
                          ? person.name!
                          : '未知影人',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _section(
    BuildContext context, {
    required IconData icon,
    required String title,
    required Widget child,
    int? count,
  }) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _panelDecoration(colors),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 21, color: colors.primary),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (count != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$count',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }

  BoxDecoration _panelDecoration(ColorScheme colors) {
    return BoxDecoration(
      color: colors.surfaceContainerLow,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.35)),
    );
  }

  Widget _networkImage(
    BuildContext context,
    String? url, {
    required IconData icon,
  }) {
    final colors = Theme.of(context).colorScheme;
    final value = url?.trim() ?? '';
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      clipBehavior: Clip.antiAlias,
      child: value.isEmpty
          ? Icon(icon, size: 38, color: colors.onSurfaceVariant)
          : CachedNetworkImage(
              imageUrl: value,
              httpHeaders: CachedNetworkImageWidget.headersForUrl(value),
              fit: BoxFit.cover,
              placeholder: (_, _) =>
                  Container(color: colors.surfaceContainerHighest),
              errorWidget: (_, _, _) =>
                  Icon(icon, size: 38, color: colors.onSurfaceVariant),
            ),
    );
  }
}
