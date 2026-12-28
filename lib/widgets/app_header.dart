import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

/// Shared full-width application header used across top-level tabs.
class AppHeader extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final List<Widget>? actions;

  const AppHeader({
    super.key,
    required this.title,
    this.actions,
  });

  @override
  Size get preferredSize => const Size.fromHeight(AppSpacing.huge);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      elevation: 0,
      toolbarHeight: AppSpacing.huge,
      titleSpacing: AppSpacing.screenHorizontal,
      title: Text(
        title,
        style: AppTypography.screenTitle.copyWith(fontWeight: FontWeight.w800),
      ),
      actions: actions,
    );
  }
}

/// Shared full-width tab strip sitting directly beneath [AppHeader].
class AppTabHeader extends StatelessWidget {
  final List<Widget> tabs;

  const AppTabHeader({super.key, required this.tabs});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: Colors.white,
      height: AppSpacing.huge,
      alignment: Alignment.centerLeft,
      child: TabBar(
        isScrollable: true,
        tabAlignment: TabAlignment.start,
        labelColor: AppColors.appPrimary,
        unselectedLabelColor: AppColors.secondary,
        labelStyle: AppTypography.tabLabel,
        unselectedLabelStyle: AppTypography.tabLabelUnselected,
        indicatorColor: AppColors.appPrimary,
        indicatorWeight: 4,
        indicatorSize: TabBarIndicatorSize.label,
        dividerColor: Colors.transparent,
        tabs: tabs,
      ),
    );
  }
}
