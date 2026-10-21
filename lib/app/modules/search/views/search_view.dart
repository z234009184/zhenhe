import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../../app_session.dart';
import '../../../common/liquid_glass_widget.dart';
import '../../../design/colors/color_font.dart';
import '../controllers/search_controller.dart';
import 'widgets/search_discovery_view.dart';
import 'widgets/search_header.dart';
import 'widgets/search_results_view.dart';

class SearchView extends GetView<SearchXController> {
  const SearchView({super.key});

  @override
  Widget build(BuildContext context) {
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (controller.focusNode.hasFocus) {
            controller.focusNode.unfocus();
          } else {
            Get.back();
          }
        },
      },
      child: PopScope(
        canPop: !app.isLargeScreenDevice,
        onPopInvokedWithResult: (didPop, result) {
          if (didPop || !app.isLargeScreenDevice) return;
          if (controller.focusNode.hasFocus) {
            controller.focusNode.unfocus();
          } else {
            Get.back();
          }
        },
        child: Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            backgroundColor: AppColors.background,
            surfaceTintColor: AppColors.transparent,
            elevation: 0,
            scrolledUnderElevation: 0,
            leadingWidth: 56,
            leading: const Center(child: LiquidGlassBackButton()),
            titleSpacing: 0,
            toolbarHeight: 72,
            title: const SearchHeader(),
            actions: const <Widget>[SizedBox(width: 16)],
          ),
          body: SafeArea(
            top: false,
            child: Obx(() {
              final body = controller.showResult.value
                  ? const SearchResultsView()
                  : const SearchDiscoveryView();
              return AnimatedSwitcher(
                duration: reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 180),
                child: KeyedSubtree(
                  key: ValueKey<bool>(controller.showResult.value),
                  child: body,
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
