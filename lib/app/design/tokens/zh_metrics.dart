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
}

abstract final class ZhSize {
  static const double minTap = 44;
  static const double button = 48;
  static const double input = 48;
  static const double navBar = 64;
  static const double formMaxWidth = 480;
  static const double contentMaxWidth = 1200;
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
