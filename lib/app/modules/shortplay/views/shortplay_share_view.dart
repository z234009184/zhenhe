import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../data/shortplay/shortplay_playback_record.dart';
import '../../../design/colors/app_colors.dart';
import '../../../design/glass/app_glass_navigation_scaffold.dart';
import '../../../routes/app_pages.dart';
import '../controllers/shortplay_share_controller.dart';

class ShortplayShareView extends StatefulWidget {
  const ShortplayShareView({super.key});

  @override
  State<ShortplayShareView> createState() => _ShortplayShareViewState();
}

class _ShortplayShareViewState extends State<ShortplayShareView> {
  final c = Get.find<ShortplayShareController>();
  NavigatorState? _navigator;
  bool get _isCurrent =>
      mounted &&
      ModalRoute.of(context)?.isCurrent == true &&
      !(_navigator?.userGestureInProgress ?? false);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final navigator = Navigator.of(context);
    if (identical(_navigator, navigator)) return;
    _navigator?.userGestureInProgressNotifier.removeListener(_onBackGesture);
    _navigator = navigator;
    navigator.userGestureInProgressNotifier.addListener(_onBackGesture);
  }

  void _onBackGesture() {
    if (_navigator?.userGestureInProgress == true) c.cancel();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_isCurrent) return;
      unawaited(c.start(isCurrent: () => _isCurrent, openPlayer: _openPlayer));
    });
  }

  Future<void> _openPlayer(ShortplayPlayerRequest request) async {
    if (!_isCurrent) return;
    FocusScope.of(context).unfocus();
    await Get.toNamed<void>(Routes.SHORTPLAY_PLAYER, arguments: request);
  }

  @override
  void dispose() {
    _navigator?.userGestureInProgressNotifier.removeListener(_onBackGesture);
    c.cancel(notify: false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    onPopInvokedWithResult: (didPop, _) {
      if (didPop) c.cancel();
    },
    child: AppGlassNavigationScaffold(
      title: '分享链接识别',
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: GetBuilder<ShortplayShareController>(
              builder: (_) => ListView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                children: [
                  Text(
                    '粘贴分享内容',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '复制分享链接或整段口令后进入此页，即可自动识别并播放第一集。也可以手动粘贴或输入。\n 支持的分享内容包括：红果短剧、红果漫剧、番茄小说等',
                    style: TextStyle(
                      height: 1.6,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.cardBackground,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          key: const ValueKey('shortplay-share-input'),
                          controller: c.input,
                          readOnly: c.busy,
                          minLines: 4,
                          maxLines: 8,
                          keyboardType: TextInputType.multiline,
                          style: TextStyle(
                            height: 1.6,
                            color: AppColors.textPrimary,
                          ),
                          decoration: InputDecoration(
                            // labelText: '分享内容',
                            hintText: '输入或粘贴分享链接、口令…',
                            hintStyle: TextStyle(
                              color: AppColors.textSecondary,
                            ),
                            border: InputBorder.none,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          alignment: WrapAlignment.end,
                          spacing: 8,
                          children: [
                            TextButton(
                              onPressed: c.busy ? null : c.clear,
                              child: const Text('清空'),
                            ),
                            TextButton.icon(
                              onPressed: c.busy ? null : c.pasteAndRecognize,
                              icon: const Icon(
                                Icons.content_paste_rounded,
                                size: 18,
                              ),
                              label: const Text('粘贴并识别'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (c.error.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        c.error,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: c.busy
                        ? null
                        : () {
                            FocusScope.of(context).unfocus();
                            unawaited(c.recognize());
                          },
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                      backgroundColor: AppColors.primary,
                    ),
                    child: c.busy
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(c.reading ? '读取中…' : '识别中…'),
                            ],
                          )
                        : const Text('开始识别'),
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
