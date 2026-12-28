import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Centralized typography scale preserving the Poppins font family and AppColors.
class AppTypography {
  static const String fontFamily = 'Poppins';

  // Display / Hero callout
  static const TextStyle display = TextStyle(
    fontSize: 32,
    fontWeight: FontWeight.w700,
    color: AppColors.primary,
    height: 1.2,
  );

  // App bar / Screen heading
  static const TextStyle screenTitle = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w700,
    color: AppColors.primary,
    letterSpacing: 0.2,
    height: 1.25,
  );

  // Section heading
  static const TextStyle sectionHeading = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: AppColors.primary,
    height: 1.3,
  );

  // Card heading / Primary item title
  static const TextStyle cardTitle = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: AppColors.primary,
    height: 1.3,
  );

  // Compact card title / Subheader
  static const TextStyle cardSubtitle = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    color: AppColors.primary,
    height: 1.3,
  );

  // Standard body copy
  static const TextStyle body = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.primary,
    height: 1.5,
  );

  // Body emphasis (names, primary rows, labels)
  static const TextStyle bodyMedium = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w500,
    color: AppColors.primary,
    height: 1.35,
  );

  // Body strong (totals, key stats, active values)
  static const TextStyle bodyBold = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    color: AppColors.primary,
    height: 1.35,
  );

  // Secondary / metadata text
  static const TextStyle secondary = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: AppColors.secondary,
    height: 1.35,
  );

  // Secondary medium (labels, badges, subtle metadata)
  static const TextStyle secondaryMedium = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: AppColors.secondary,
    height: 1.3,
  );

  // Caption / micro-label
  static const TextStyle caption = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w500,
    color: AppColors.secondary,
    height: 1.25,
  );

  // Button text
  static const TextStyle button = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    height: 1.2,
  );

  // Tab bar labels
  static const TextStyle tabLabel = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w600,
  );

  static const TextStyle tabLabelUnselected = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w400,
  );

  // Table header
  static const TextStyle tableHeader = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    color: AppColors.primary,
    letterSpacing: 0.2,
  );

  // Category chip label
  static const TextStyle chip = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w600,
  );

  // Result / dismissal / live status accent
  static const TextStyle resultText = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: AppColors.result,
    height: 1.3,
  );

  // Score emphasis
  static const TextStyle scorePrimary = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: AppColors.primary,
  );

  static const TextStyle scoreCompact = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    color: AppColors.primary,
  );
}
