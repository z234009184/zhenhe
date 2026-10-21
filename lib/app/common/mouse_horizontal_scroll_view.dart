import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

class MouseHorizontalScrollView extends StatefulWidget {
  final Widget Function(BuildContext context, ScrollController controller)
  builder;
  final ScrollController? controller;

  const MouseHorizontalScrollView({
    super.key,
    required this.builder,
    this.controller,
  });

  @override
  State<MouseHorizontalScrollView> createState() =>
      _MouseHorizontalScrollViewState();
}

class _MouseHorizontalScrollViewState extends State<MouseHorizontalScrollView> {
  late ScrollController _controller;

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? ScrollController();
  }

  @override
  void dispose() {
    if (widget.controller == null) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(
        dragDevices: {
          PointerDeviceKind.touch,
          PointerDeviceKind.mouse,
          PointerDeviceKind.trackpad,
        },
      ),
      child: Listener(
        onPointerSignal: (pointerSignal) {
          if (pointerSignal is PointerScrollEvent) {
            // 将鼠标的上下滚动增量（dy）映射为控制器的横向滚动
            if (pointerSignal.scrollDelta.dy != 0 &&
                pointerSignal.scrollDelta.dx == 0) {
              final newOffset =
                  _controller.offset + pointerSignal.scrollDelta.dy;
              _controller.jumpTo(
                newOffset.clamp(0.0, _controller.position.maxScrollExtent),
              );
            }
          }
        },
        child: widget.builder(context, _controller),
      ),
    );
  }
}
