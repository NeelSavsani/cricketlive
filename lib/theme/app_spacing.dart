import 'package:flutter/material.dart';

/// Centralized spacing, layout, border-radius, and icon-size tokens.
/// Follows an 8-point grid with 4-point intermediate steps.
class AppSpacing {
  // Core spacing scale
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;
  static const double huge = 40;
  static const double massive = 48;

  // Screen-level semantic tokens (preserving existing visual identity)
  static const double screenEdges = md; // 12
  static const double screenHorizontal = lg; // 16
  static const double listTop = md; // 12
  static const double listBottom = xl; // 20
  static const double cardGap = md; // 12
  static const double cardPadding = md; // 12
  static const double sectionGap = lg; // 16

  // Common EdgeInsets presets
  static const EdgeInsets screenPadding = EdgeInsets.symmetric(
    horizontal: screenEdges,
  );
  static const EdgeInsets cardInsets = EdgeInsets.all(cardPadding);
  static const EdgeInsets sectionCardInsets = EdgeInsets.symmetric(
    horizontal: md,
    vertical: md,
  );

  // Standardized border radii
  static const double radiusXS = 4;
  static const double radiusSM = 6;
  static const double radiusMD = 10;
  static const double radiusLG = 12;
  static const double radiusXL = 16;
  static const double radiusPill = 20;

  // Common icon sizes
  static const double iconXS = 12;
  static const double iconSM = 16;
  static const double iconMD = 20;
  static const double iconLG = 24;
}
