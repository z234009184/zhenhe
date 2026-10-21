import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

/// 适用于背景、点缀等非任务型动画的低功耗 Lottie。
///
/// 动画只在页面可见且应用位于前台时播放，并在累计播放到 [activeDuration]
/// 后停留在当前帧。系统开启“减少动态效果”时不会启动动画。
class PowerAwareLottie extends StatefulWidget {
  const PowerAwareLottie.asset(
    this.asset, {
    super.key,
    this.width,
    this.height,
    this.fit,
    this.alignment = Alignment.center,
    this.activeDuration = const Duration(seconds: 10),
    this.framesPerSecond = 30,
    this.onAnimationStateChanged,
  });

  final String asset;
  final double? width;
  final double? height;
  final BoxFit? fit;
  final AlignmentGeometry alignment;
  final Duration activeDuration;
  final double framesPerSecond;

  @visibleForTesting
  final ValueChanged<bool>? onAnimationStateChanged;

  @override
  State<PowerAwareLottie> createState() => _PowerAwareLottieState();
}

class _PowerAwareLottieState extends State<PowerAwareLottie>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _controller;
  Timer? _stopTimer;
  AppLifecycleState _lifecycleState = AppLifecycleState.resumed;
  DateTime? _playStartedAt;
  Duration _playedDuration = Duration.zero;
  bool _compositionLoaded = false;
  bool _reduceMotion = false;
  bool _tickerEnabled = true;
  bool _isAnimating = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = AnimationController(vsync: this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    _tickerEnabled = TickerMode.valuesOf(context).enabled;
    _syncAnimationState();
  }

  @override
  void didUpdateWidget(covariant PowerAwareLottie oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.asset != oldWidget.asset ||
        widget.activeDuration != oldWidget.activeDuration) {
      _pauseAnimation();
      _playedDuration = Duration.zero;
      _compositionLoaded = false;
      _controller.reset();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _lifecycleState = state;
    _syncAnimationState();
  }

  void _onLoaded(LottieComposition composition) {
    _controller.duration = composition.duration;
    _compositionLoaded = true;
    _syncAnimationState();
  }

  bool get _canAnimate =>
      _compositionLoaded &&
      !_reduceMotion &&
      _tickerEnabled &&
      _lifecycleState == AppLifecycleState.resumed &&
      _playedDuration < widget.activeDuration;

  void _syncAnimationState() {
    if (!_canAnimate) {
      _pauseAnimation();
      return;
    }
    _startAnimation();
  }

  void _startAnimation() {
    if (_isAnimating) return;

    final remaining = widget.activeDuration - _playedDuration;
    if (remaining <= Duration.zero) return;

    _isAnimating = true;
    _playStartedAt = DateTime.now();
    _controller.repeat();
    _stopTimer = Timer(remaining, _finishAnimation);
    widget.onAnimationStateChanged?.call(true);
  }

  void _pauseAnimation() {
    if (!_isAnimating) return;

    final startedAt = _playStartedAt;
    if (startedAt != null) {
      _playedDuration += DateTime.now().difference(startedAt);
      if (_playedDuration > widget.activeDuration) {
        _playedDuration = widget.activeDuration;
      }
    }
    _playStartedAt = null;
    _stopTimer?.cancel();
    _stopTimer = null;
    _controller.stop(canceled: false);
    _isAnimating = false;
    widget.onAnimationStateChanged?.call(false);
  }

  void _finishAnimation() {
    _playedDuration = widget.activeDuration;
    _playStartedAt = null;
    _stopTimer = null;
    _controller.stop(canceled: false);
    if (_isAnimating) {
      _isAnimating = false;
      widget.onAnimationStateChanged?.call(false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Lottie.asset(
      widget.asset,
      controller: _controller,
      width: widget.width,
      height: widget.height,
      fit: widget.fit,
      alignment: widget.alignment,
      repeat: false,
      frameRate: FrameRate(widget.framesPerSecond),
      onLoaded: _onLoaded,
    );
  }
}
