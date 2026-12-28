import 'package:flutter/material.dart';

/// Skala teks yang mengikuti pengaturan ukuran huruf perangkat.
abstract final class AppTypography {
  static const double captionSize = 12;
  static const double bodySize = 14;
  static const double sectionSize = 16;
  static const double titleSize = 20;
  static const double headlineSize = 24;

  static const headline = TextStyle(
    fontSize: headlineSize,
    fontWeight: FontWeight.w700,
    height: 1.3,
  );
  static const title = TextStyle(
    fontSize: titleSize,
    fontWeight: FontWeight.w700,
    height: 1.3,
  );
  static const sectionTitle = TextStyle(
    fontSize: sectionSize,
    fontWeight: FontWeight.w700,
    height: 1.4,
  );
  static const bodyLarge = TextStyle(fontSize: sectionSize, height: 1.5);
  static const body = TextStyle(fontSize: bodySize, height: 1.5);
  static const caption = TextStyle(fontSize: captionSize, height: 1.5);
  static const label = TextStyle(
    fontSize: bodySize,
    fontWeight: FontWeight.w600,
    height: 1.4,
  );
  static const badge = TextStyle(
    fontSize: captionSize,
    fontWeight: FontWeight.w600,
    height: 1.35,
  );

  static const textTheme = TextTheme(
    headlineSmall: headline,
    titleLarge: title,
    titleMedium: sectionTitle,
    titleSmall: label,
    bodyLarge: bodyLarge,
    bodyMedium: body,
    bodySmall: caption,
    labelLarge: label,
    labelMedium: badge,
    labelSmall: badge,
  );
}
