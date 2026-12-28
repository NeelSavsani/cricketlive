import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

class ExitConfirmationDialog extends StatelessWidget {
  const ExitConfirmationDialog({super.key});

  static Future<bool> show(BuildContext context) async {
    return await showDialog<bool>(
          context: context,
          builder: (context) => const ExitConfirmationDialog(),
        ) ??
        false;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusXL),
      ),
      icon: const Icon(
        Icons.exit_to_app,
        color: AppColors.appPrimary,
        size: AppSpacing.xxl + AppSpacing.xs,
      ),
      title: Text(
        'Exit Cricket Live?',
        style: AppTypography.sectionHeading.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
      content: Text(
        'Are you sure you want to exit the app?',
        textAlign: TextAlign.center,
        style: AppTypography.body.copyWith(color: AppColors.secondary),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          style: TextButton.styleFrom(
            foregroundColor: AppColors.secondary,
            textStyle: AppTypography.button,
          ),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.appPrimary,
            textStyle: AppTypography.button,
          ),
          child: const Text('Exit'),
        ),
      ],
    );
  }
}
