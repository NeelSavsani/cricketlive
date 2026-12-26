import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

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
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      icon: const Icon(Icons.exit_to_app, color: AppColors.appPrimary, size: 30),
      title: const Text(
        'Exit Cricket Live?',
        style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold),
      ),
      content: const Text(
        'Are you sure you want to exit the app?',
        textAlign: TextAlign.center,
        style: TextStyle(color: AppColors.secondary),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          style: TextButton.styleFrom(foregroundColor: AppColors.secondary),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: FilledButton.styleFrom(backgroundColor: AppColors.appPrimary),
          child: const Text('Exit'),
        ),
      ],
    );
  }
}
