import 'package:flutter/animation.dart';

abstract final class ZhSpace {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
  static const double pagePhone = 16;
  static const double pageWide = 24;
}

abstract final class ZhRadius {
  static const double poster = 8;
  static const double card = 12;
  static const double sheet = 16;
  static const double hero = 24;
}

abstract final class ZhSize {
  static const double minTap = 44;
  static const double button = 48;
  static const double input = 48;
  static const double navBar = 64;
  static const double formMaxWidth = 480;
  static const double contentMaxWidth = 1200;
  static const double featureIcon = 48;
  static const double featureArt = 80;
  static const double compactRail = 72;
  static const double expandedRail = 152;
}

abstract final class ZhMotion {
  static const Duration fast = Duration(milliseconds: 150);
  static const Duration normal = Duration(milliseconds: 250);
  static const Curve curve = Curves.easeOut;
}

abstract final class ZhBlur {
  static const double sigma = 20;
  static const double overlayOpacity = 0.8;
}

/// 底部导航选中态与按压反馈。
abstract final class ZhBottomBarStyle {
  static const double indicatorWidth = 56;
  static const double indicatorHeight = 32;
  static const double indicatorOpacity = 0.14;
  static const double selectedScale = 1.06;
  static const double selectedLift = 1;
  static const double pressedScale = 0.92;
  static const double dividerWidth = 1;
}
