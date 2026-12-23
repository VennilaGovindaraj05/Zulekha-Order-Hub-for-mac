import 'package:flutter/material.dart';
import 'package:zulekha_food_app_v2/common/app_colour.dart';
import 'package:zulekha_food_app_v2/common/app_font.dart';
import 'package:zulekha_food_app_v2/common/app_sizes.dart';

class AreaManagerBottomNav extends StatelessWidget {
  const AreaManagerBottomNav({super.key, required this.currentIndex, required this.onTap});
  final int currentIndex;
  final ValueChanged<int>? onTap;
  @override
  Widget build(BuildContext context) {
    const tabs = [(Icons.home_outlined, 'Home'), (Icons.groups_outlined, 'Customers'),
      (Icons.access_time_rounded, 'Credit'), (Icons.location_on_outlined, 'Visits'),
      (Icons.bar_chart_rounded, 'Reports')];
    return Material(color: Colors.white, elevation: 14, child: SafeArea(top: false,
      child: SizedBox(height: AppSizes.navHeight, child: Row(children: List.generate(tabs.length, (index) {
        final selected = currentIndex == index;
        final color = selected ? AppColors.primary : Colors.black;
        return Expanded(child: InkWell(onTap: onTap == null ? null : () => onTap!(index),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(tabs[index].$1, size: AppSizes.navIcon, color: color),
            const SizedBox(height: 3),
            Text(tabs[index].$2, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: AppFonts.jakarta(fontSize: AppSizes.navFont, color: color,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600)),
          ])));
      })))));
  }
}
