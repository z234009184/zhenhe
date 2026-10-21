import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../design/colors/color_font.dart';
import '../controllers/music_browse_controller.dart';
import '../controllers/music_player_controller.dart';
import '../widgets/music_track_tile.dart';
import '../widgets/music_visuals.dart';

class MusicSearchView extends GetView<MusicBrowseController> {
  const MusicSearchView({super.key});

  MusicPlayerController get player => Get.find<MusicPlayerController>();

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.background,
      child: SafeArea(
        child: Column(
          children: [
            _buildHeader(context),
            Expanded(child: _buildBody(context)),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        MusicLayout.isWide(context) ? 24 : 12,
        12,
        MusicLayout.isWide(context) ? 24 : 12,
        10,
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: '关闭搜索',
            onPressed: controller.closeSearch,
            icon: const Icon(CupertinoIcons.back),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                color: MusicVisuals.surface(context),
                borderRadius: BorderRadius.circular(18),
                border: MusicVisuals.cardBorder(context),
              ),
              child: TextField(
                controller: controller.searchController,
                focusNode: controller.searchFocusNode,
                textInputAction: TextInputAction.search,
                onSubmitted: controller.search,
                decoration: InputDecoration(
                  border: InputBorder.none,
                  hintText: '搜索歌曲、歌手、专辑',
                  prefixIcon: const Icon(CupertinoIcons.search),
                  suffixIcon: Obx(() {
                    final keyword = controller.searchKeyword.value;
                    return controller.searchController.text.isEmpty &&
                            keyword.isEmpty
                        ? const SizedBox.shrink()
                        : IconButton(
                            tooltip: '清空搜索',
                            onPressed: controller.clearSearch,
                            icon: const Icon(
                              CupertinoIcons.clear_circled_solid,
                            ),
                          );
                  }),
                ),
                onChanged: (_) => controller.searchKeyword.refresh(),
              ),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(onPressed: controller.search, child: const Text('搜索')),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    return Obx(() {
      if (controller.isSearching.value && controller.searchResults.isEmpty) {
        return const Center(child: CupertinoActivityIndicator(radius: 16));
      }

      if (controller.searchError.value != null) {
        return MusicEmptyState(
          icon: CupertinoIcons.exclamationmark_circle,
          title: '没有搜到音乐',
          message: controller.searchError.value!,
          actionLabel: '重新搜索',
          onAction: controller.search,
        );
      }

      if (controller.searchResults.isNotEmpty) {
        return _buildResults(context);
      }

      if (controller.searchKeyword.value.isNotEmpty) {
        return const MusicEmptyState(
          icon: CupertinoIcons.search,
          title: '没有匹配结果',
          message: '换一个歌名、歌手或专辑关键词试试。',
        );
      }

      return _buildSearchLanding(context);
    });
  }

  Widget _buildSearchLanding(BuildContext context) {
    return ListView(
      padding: EdgeInsets.fromLTRB(
        MusicLayout.isWide(context) ? 32 : 18,
        16,
        MusicLayout.isWide(context) ? 32 : 18,
        48,
      ),
      children: [
        Text('搜索范围', style: AppTextStyle.headlineSmall),
        const SizedBox(height: 12),
        _buildSources(),
        const SizedBox(height: 30),
        Row(
          children: [
            Expanded(child: Text('最近搜索', style: AppTextStyle.headlineSmall)),
            if (controller.searchHistory.isNotEmpty)
              TextButton(
                onPressed: controller.clearSearchHistory,
                child: const Text('清空'),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (controller.searchHistory.isEmpty)
          MusicGlassSurface(
            child: Row(
              children: [
                Icon(CupertinoIcons.clock, color: AppColors.textTertiary),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    '搜索过的关键词会保存在这里',
                    style: AppTextStyle.bodyMedium.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: controller.searchHistory.map((keyword) {
              return InputChip(
                label: Text(keyword),
                onPressed: () => controller.searchFromHistory(keyword),
                onDeleted: () => controller.removeSearchHistory(keyword),
                deleteButtonTooltipMessage: '删除 $keyword',
              );
            }).toList(),
          ),
      ],
    );
  }

  Widget _buildSources() {
    const names = {
      'netease': '网易云',
      'qq': 'QQ音乐',
      'kuwo': '酷我',
      'joox': 'JOOX',
    };
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: names.entries.map((entry) {
        final selected = controller.enabledSources[entry.key] == true;
        return FilterChip(
          selected: selected,
          label: Text(entry.value),
          avatar: Icon(
            selected
                ? CupertinoIcons.check_mark_circled_solid
                : CupertinoIcons.circle,
            size: 16,
          ),
          onSelected: (_) => controller.toggleSource(entry.key),
        );
      }).toList(),
    );
  }

  Future<void> _playResult(int index) async {
    controller.searchFocusNode.unfocus();
    await player.playSearchResults(controller.searchResults, index);
  }

  Widget _buildResults(BuildContext context) {
    return ListView.builder(
      key: const PageStorageKey('music-search-results'),
      padding: EdgeInsets.fromLTRB(
        MusicLayout.isWide(context) ? 32 : 12,
        8,
        MusicLayout.isWide(context) ? 32 : 12,
        120,
      ),
      itemCount: controller.searchResults.length + 2,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(6, 10, 6, 12),
            child: Text(
              '“${controller.searchKeyword.value}”的结果',
              style: AppTextStyle.headlineSmall,
            ),
          );
        }
        if (index == 1) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 14),
            child: FilledButton.icon(
              onPressed: () => _playResult(0),
              icon: const Icon(CupertinoIcons.play_fill),
              label: const Text('播放全部'),
            ),
          );
        }

        final trackIndex = index - 2;
        final track = controller.searchResults[trackIndex];
        return Obx(() {
          final isCurrent = player.currentTrack?.uid == track.uid;
          return MusicTrackTile(
            track: track,
            index: trackIndex,
            isPlaying: isCurrent,
            isLoading: player.isTrackLoading(track),
            isPlaybackActive: isCurrent && player.isPlaying,
            onTap: () => _playResult(trackIndex),
          );
        });
      },
    );
  }
}
