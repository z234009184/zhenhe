import 'package:zhenhe/app/design/colors/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import '../controllers/shortplay_validation_controller.dart';
import 'shortplay_native_surface.dart';

/// 独立于首页旧短剧的验证内容；移动端单集播放与解析验证。
class ShortplayValidationView extends StatelessWidget {
  const ShortplayValidationView({super.key});

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.background,
    child: SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 112),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: (constraints.maxHeight - 144).clamp(
                0,
                double.infinity,
              ),
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.play_circle_outline,
                    size: 56,
                    color: AppColors.primary,
                  ),
                  const SizedBox(height: 20),
                  Text(
                    '短剧播放验证',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: AppColors.textPrimary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    Get.find<ShortplayValidationController>().canCheckNative
                        ? (defaultTargetPlatform == TargetPlatform.iOS
                              ? 'iOS 原生库验证'
                              : 'Android 原生库验证')
                        : '原生库尚未接入',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: AppColors.textPrimary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  if (Get.find<ShortplayValidationController>().canCheckNative)
                    const _NativeLibraryCheck(),
                  if (Get.find<ShortplayValidationController>().canCheckNative)
                    const _CatalogCheck(),
                  const SizedBox(height: 12),
                  Text(
                    '支持串行切集与失败重试；当前不预加载下一集。',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _NativeLibraryCheck extends GetView<ShortplayValidationController> {
  const _NativeLibraryCheck();

  @override
  Widget build(BuildContext context) => Obx(() {
    final result = controller.capabilities.value;
    return Column(
      children: [
        const SizedBox(height: 16),
        FilledButton(
          onPressed:
              controller.isChecking.value ||
                  controller.isLoadingCatalog.value ||
                  controller.isLoadingEpisodes.value ||
                  controller.isResolving.value ||
                  controller.isSwitchingEpisode.value ||
                  controller.hasPlayback
              ? null
              : controller.checkNativeLibraries,
          child: Text(controller.isChecking.value ? '检查中…' : '检查原生库'),
        ),
        const SizedBox(height: 12),
        if (controller.checkMessage.value.isNotEmpty)
          Text(
            controller.checkMessage.value,
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textPrimary),
          ),
        if (result != null) ...[
          const SizedBox(height: 8),
          Text(
            '架构：${result.abi} · 页面大小：${result.pageSize} 字节',
            textAlign: TextAlign.center,
          ),
          Text('解密库加载：${result.cryptoAvailable ? "通过" : "不可用"}'),
          const SizedBox(height: 8),
          Text(
            result.platform == 'android'
                ? '加载通过不代表已验证解密播放或 16 KB 设备兼容。'
                : '自检通过不代表已验证解密播放。',
            textAlign: TextAlign.center,
          ),
        ],
      ],
    );
  });
}

class _CatalogCheck extends GetView<ShortplayValidationController> {
  const _CatalogCheck();
  @override
  Widget build(BuildContext context) => Obx(() {
    final selected = controller.selectedSeries.value;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 720),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 24),
          Text(
            '真实目录与资源解析',
            style: Theme.of(context).textTheme.titleLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          if (!controller.nativeReady.value)
            const Text('原生库自检失败时可先检查网络，目录仍可直接加载。', textAlign: TextAlign.center),
          if (selected == null) ...[
            FilledButton.tonal(
              onPressed:
                  controller.nativeReady.value &&
                      !controller.isLoadingCatalog.value
                  ? controller.loadCatalog
                  : null,
              child: Text(
                controller.isLoadingCatalog.value ? '正在加载目录…' : '加载真实目录',
              ),
            ),
            if (controller.catalogMessage.value.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  controller.catalogMessage.value,
                  textAlign: TextAlign.center,
                ),
              ),
            for (final series in controller.series)
              Card(
                child: ListTile(
                  leading: SizedBox(
                    width: 48,
                    height: 64,
                    child: series.cover == null
                        ? const Icon(Icons.movie_outlined)
                        : Image.network(
                            series.cover.toString(),
                            fit: BoxFit.cover,
                            errorBuilder: (_, error, stack) =>
                                const Icon(Icons.broken_image_outlined),
                          ),
                  ),
                  title: Text(series.title),
                  subtitle: const Text('查看剧集并检查播放资源'),
                  trailing: const Icon(Icons.chevron_right),
                  enabled: !controller.isLoadingCatalog.value,
                  onTap: () => controller.loadEpisodes(series),
                ),
              ),
          ] else ...[
            TextButton.icon(
              onPressed: controller.returnToCatalog,
              icon: const Icon(Icons.arrow_back),
              label: const Text('返回目录'),
            ),
            Text(
              selected.title,
              style: Theme.of(context).textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            if (controller.isLoadingEpisodes.value)
              const LinearProgressIndicator(semanticsLabel: '正在加载剧集'),
            if (controller.episodeMessage.value.isNotEmpty) ...[
              Text(
                controller.episodeMessage.value,
                textAlign: TextAlign.center,
              ),
              TextButton(
                onPressed: () => controller.loadEpisodes(selected),
                child: const Text('重试加载剧集'),
              ),
            ],
            if (controller.playback.value != null)
              ShortplayNativeSurface(
                controller: controller.playback.value!,
                onStop: controller.stopPlayback,
              ),
            if (controller.episodes.isNotEmpty) ...[
              Text(
                controller.hasPlayback || controller.isSwitchingEpisode.value
                    ? '播放中可直接切换剧集'
                    : '点击剧集检查播放资源',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.cardBackground,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.divider),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        IconButton(
                          key: const ValueKey('shortplay-previous-episode'),
                          tooltip: '上一集',
                          onPressed: controller.canSelectPrevious
                              ? controller.previousEpisode
                              : null,
                          icon: const Icon(Icons.skip_previous),
                        ),
                        Expanded(
                          child: Text(
                            '选集',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(color: AppColors.textPrimary),
                          ),
                        ),
                        IconButton(
                          key: const ValueKey('shortplay-next-episode'),
                          tooltip: '下一集',
                          onPressed: controller.canSelectNext
                              ? controller.nextEpisode
                              : null,
                          icon: const Icon(Icons.skip_next),
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        for (
                          var index = 0;
                          index < controller.episodes.length;
                          index++
                        )
                          ChoiceChip(
                            label: Text(
                              controller.episodes[index].displayTitle,
                            ),
                            selected:
                                controller.selectedEpisode.value?.videoId ==
                                controller.episodes[index].videoId,
                            selectedColor: AppColors.primary.withValues(
                              alpha: 0.22,
                            ),
                            backgroundColor: AppColors.surface,
                            labelStyle: TextStyle(
                              color:
                                  controller.selectedEpisode.value?.videoId ==
                                      controller.episodes[index].videoId
                                  ? AppColors.primary
                                  : AppColors.textPrimary,
                            ),
                            tooltip:
                                '选择${controller.episodes[index].displayTitle}',
                            onSelected: (_) {
                              final player = controller.playback.value;
                              if (controller.hasPlayback ||
                                  controller.isSwitchingEpisode.value ||
                                  (player != null &&
                                      player.message.value.isNotEmpty)) {
                                controller.selectEpisode(index);
                              } else {
                                controller.checkEpisode(
                                  controller.episodes[index],
                                );
                              }
                            },
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            if (controller.isSwitchingEpisode.value) ...[
              const SizedBox(height: 12),
              const LinearProgressIndicator(semanticsLabel: '正在切换剧集'),
              const SizedBox(height: 8),
              Text(
                '正在切换到${controller.selectedEpisode.value?.displayTitle ?? "目标剧集"}…',
                textAlign: TextAlign.center,
              ),
            ],
            if (controller.canPlayMobile &&
                controller.selectedEpisode.value != null &&
                !controller.hasPlayback &&
                !controller.isSwitchingEpisode.value &&
                !controller.isResolving.value)
              FilledButton.icon(
                onPressed:
                    controller.playback.value?.message.value.isNotEmpty == true
                    ? controller.retrySelectedEpisode
                    : () => controller.playEpisode(
                        controller.selectedEpisode.value!,
                      ),
                icon: const Icon(Icons.play_arrow),
                label: Text(
                  controller.playback.value?.message.value.isNotEmpty == true
                      ? '重试播放本集'
                      : '播放本集',
                ),
              ),
            if (controller.isResolving.value)
              const Padding(
                padding: EdgeInsets.only(top: 16),
                child: LinearProgressIndicator(semanticsLabel: '正在解析播放资源'),
              ),
            if (controller.resourceMessage.value.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                '${controller.selectedEpisode.value?.displayTitle ?? ""} · ${controller.resourceMessage.value}',
                textAlign: TextAlign.center,
              ),
              if (!controller.isResolving.value &&
                  controller.selectedEpisode.value != null)
                TextButton(
                  onPressed: () => controller.checkEpisode(
                    controller.selectedEpisode.value!,
                  ),
                  child: const Text('重新解析本集'),
                ),
            ],
          ],
        ],
      ),
    );
  });
}
