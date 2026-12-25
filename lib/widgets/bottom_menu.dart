import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/app_colors.dart';

class BottomMenu extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const BottomMenu({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  static const labels = ['Home', 'Matches', 'Contest', 'Updates', 'More'];
  static const _outlineIcons = [
    'assets/icons/home_outline.svg',
    'assets/icons/matches_outline.svg',
    'assets/icons/contest_outline.svg',
    'assets/icons/updates_outline.svg',
    'assets/icons/more_outline.svg',
  ];
  static const _filledIcons = [
    'assets/icons/home_filled.svg',
    'assets/icons/matches_filled.svg',
    'assets/icons/contest_filled.svg',
    'assets/icons/updates_filled.svg',
    'assets/icons/more_filled.svg',
  ];

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(
        splashFactory: NoSplash.splashFactory,
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        hoverColor: Colors.transparent,
        focusColor: Colors.transparent,
      ),
      child: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.white,
        selectedItemColor: AppColors.appPrimary,
        unselectedItemColor: AppColors.secondary,
        selectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600),
        currentIndex: currentIndex,
        onTap: onTap,
        items: List.generate(labels.length, (index) {
          final isSelected = index == currentIndex;
          return BottomNavigationBarItem(
            icon: SvgPicture.asset(
              isSelected ? _filledIcons[index] : _outlineIcons[index],
              width: 24,
              height: 24,
              colorFilter: ColorFilter.mode(
                isSelected ? AppColors.appPrimary : AppColors.secondary,
                BlendMode.srcIn,
              ),
            ),
            label: labels[index],
          );
        }),
      ),
    );
  }
}
