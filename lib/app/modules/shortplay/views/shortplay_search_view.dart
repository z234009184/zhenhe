import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../data/shortplay/shortplay_models.dart';
import '../../../design/colors/app_colors.dart';
import '../../../design/glass/app_glass_navigation_scaffold.dart';
import '../../../routes/app_pages.dart';
import '../controllers/shortplay_search_controller.dart';
import 'shortplay_loading_indicator.dart';
import 'shortplay_series_collection.dart';

class ShortplaySearchView extends StatefulWidget {
  const ShortplaySearchView({super.key});
  @override
  State<ShortplaySearchView> createState() => _ShortplaySearchViewState();
}

class _ShortplaySearchViewState extends State<ShortplaySearchView> {
  final c = Get.find<ShortplaySearchController>();
  final scroll = ScrollController();
  bool _opening = false;
  @override
  void initState() {
    super.initState();
    scroll.addListener(_scroll);
  }

  void _scroll() {
    if (scroll.hasClients && scroll.position.extentAfter < 300) {
      unawaited(c.loadMore());
    }
  }

  void _submit(String value) {
    FocusScope.of(context).unfocus();
    if (scroll.hasClients) scroll.jumpTo(0);
    unawaited(c.search(value));
  }

  Future<void> _play(ShortplaySeries series) async {
    if (_opening) return;
    _opening = true;
    try {
      await Get.toNamed(Routes.SHORTPLAY_PLAYER, arguments: series);
    } finally {
      _opening = false;
    }
  }

  @override
  void dispose() {
    scroll.removeListener(_scroll);
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppGlassNavigationScaffold(
    title: '短剧搜索',
    backgroundColor: AppColors.background,
    body: SafeArea(
      child: GetBuilder<ShortplaySearchController>(
        builder: (_) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const ValueKey('shortplay-search-input'),
                      controller: c.input,
                      textInputAction: TextInputAction.search,
                      onSubmitted: _submit,
                      style: TextStyle(color: AppColors.textPrimary),
                      decoration: InputDecoration(
                        hintText: '搜索剧名',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: IconButton(
                          tooltip: '清空搜索',
                          onPressed: c.clear,
                          icon: const Icon(Icons.close_rounded, size: 18),
                        ),
                        filled: true,
                        fillColor: AppColors.cardBackground,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: () => _submit(c.input.text),
                    child: const Text('搜索'),
                  ),
                ],
              ),
            ),
            if (c.storageError.isNotEmpty)
              Padding(
                padding: const EdgeInsets.all(8),
                child: Text(
                  c.storageError,
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
            Expanded(
              child: !c.submitted
                  ? _history()
                  : ShortplaySeriesCollection(
                      controller: scroll,
                      items: c.items,
                      onOpen: (series) => _play(series),
                      footer: _footer(),
                    ),
            ),
          ],
        ),
      ),
    ),
  );
  Widget _history() => SingleChildScrollView(
    padding: const EdgeInsets.symmetric(horizontal: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '最近搜索',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            if (c.history.isNotEmpty)
              TextButton(onPressed: c.clearHistory, child: const Text('清空')),
          ],
        ),
        if (c.history.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 32),
            child: Text(
              '输入剧名，发现喜欢的短剧',
              style: TextStyle(color: AppColors.textTertiary),
            ),
          ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final key in c.history)
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 240),
                child: InputChip(
                  label: Text(
                    key,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onPressed: () => _submit(key),
                  onDeleted: () => c.removeHistory(key),
                  deleteButtonTooltipMessage: '删除这条搜索',
                  deleteIcon: const Icon(Icons.close_rounded, size: 15),
                  side: BorderSide.none,
                  backgroundColor: AppColors.cardBackground,
                  labelStyle: TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
          ],
        ),
      ],
    ),
  );
  Widget _footer() => Padding(
    padding: const EdgeInsets.symmetric(vertical: 32),
    child: Center(
      child: c.loading
          ? const ShortplayLoadingIndicator(label: '搜索短剧')
          : c.error.isNotEmpty
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(c.error, style: TextStyle(color: AppColors.textSecondary)),
                TextButton(onPressed: c.retry, child: const Text('重试')),
              ],
            )
          : c.nextOffset != null
          ? TextButton(onPressed: c.loadMore, child: const Text('加载更多'))
          : Text(
              c.items.isEmpty ? '没有找到相关短剧，试试其他剧名' : '已经到底了',
              style: TextStyle(color: AppColors.textTertiary),
            ),
    ),
  );
}
