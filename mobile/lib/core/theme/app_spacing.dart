import 'package:flutter/widgets.dart';

/// Jarak bersama dalam kelipatan 4dp.
abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;

  static const pagePadding = EdgeInsets.all(lg);
  static const cardPadding = EdgeInsets.all(lg);
  static const buttonPadding = EdgeInsets.symmetric(
    horizontal: lg,
    vertical: md,
  );
}
