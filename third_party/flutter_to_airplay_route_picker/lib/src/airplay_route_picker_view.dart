import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 只创建系统 AVRoutePickerView，不创建或管理播放器。
class AirPlayRoutePickerView extends StatefulWidget {
  const AirPlayRoutePickerView({
    super.key,
    this.prioritizesVideoDevices = true,
    this.tintColor,
    this.activeTintColor,
    this.backgroundColor,
    this.height = 44,
    this.width = 44,
    this.onShowPickerView,
    this.onClosePickerView,
  });

  final bool prioritizesVideoDevices;
  final Color? tintColor;
  final Color? activeTintColor;
  final Color? backgroundColor;
  final double height;
  final double width;
  final VoidCallback? onShowPickerView;
  final VoidCallback? onClosePickerView;

  @override
  State<AirPlayRoutePickerView> createState() => _AirPlayRoutePickerViewState();
}

class _AirPlayRoutePickerViewState extends State<AirPlayRoutePickerView> {
  MethodChannel? _channel;

  Map<String, Object> get _creationParams => <String, Object>{
    'prioritizesVideoDevices': widget.prioritizesVideoDevices,
    if (widget.tintColor != null) 'tintColor': _color(widget.tintColor!),
    if (widget.activeTintColor != null)
      'activeTintColor': _color(widget.activeTintColor!),
    if (widget.backgroundColor != null)
      'backgroundColor': _color(widget.backgroundColor!),
  };

  Map<String, double> _color(Color value) => <String, double>{
    'red': value.r,
    'green': value.g,
    'blue': value.b,
    'alpha': value.a,
  };

  void _onPlatformViewCreated(int id) {
    _channel?.setMethodCallHandler(null);
    _channel = MethodChannel('flutter_to_airplay#$id')
      ..setMethodCallHandler((call) async {
        if (call.method == 'onShowPickerView') {
          widget.onShowPickerView?.call();
        } else if (call.method == 'onClosePickerView') {
          widget.onClosePickerView?.call();
        }
      });
  }

  @override
  void dispose() {
    _channel?.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (defaultTargetPlatform != TargetPlatform.iOS) {
      return const SizedBox.shrink();
    }
    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: UiKitView(
        viewType: 'airplay_route_picker_view',
        creationParamsCodec: const StandardMessageCodec(),
        creationParams: _creationParams,
        onPlatformViewCreated: _onPlatformViewCreated,
      ),
    );
  }
}
