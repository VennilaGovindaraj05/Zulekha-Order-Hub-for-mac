import 'package:flutter/material.dart';
import 'package:zulekha_food_app_v2/common/app_colour.dart';
import 'package:zulekha_food_app_v2/common/app_font.dart';
import 'package:zulekha_food_app_v2/common/app_sizes.dart';


class AppNavItem extends StatelessWidget {
  const AppNavItem({super.key, required this.icon, required this.label,
    required this.selected, required this.onTap});
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Expanded(child: InkWell(onTap: onTap,
    child: Padding(padding: const EdgeInsets.symmetric(vertical: 7),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(icon, size: AppSizes.navIcon, color: selected ? AppColors.primary : Colors.black),
        const SizedBox(height: 3),
        Text(label, style: AppFonts.jakarta(fontSize: AppSizes.navFont,
          fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
          color: selected ? AppColors.primary : Colors.black)),
      ]))));
}
class AppBottomNav extends StatelessWidget {
  const AppBottomNav({super.key, required this.currentIndex, required this.onTap,
    this.selectedItemColor = AppColors.primary, this.unselectedItemColor = Colors.black});
  final int currentIndex;
  final ValueChanged<int>? onTap;
  final Color selectedItemColor, unselectedItemColor;
  @override
  Widget build(BuildContext context) => BottomNavigationBar(
    type: BottomNavigationBarType.fixed, currentIndex: currentIndex, onTap: onTap,
    selectedItemColor: selectedItemColor, unselectedItemColor: unselectedItemColor,
    selectedLabelStyle: AppFonts.jakarta(fontSize: AppSizes.navFont, fontWeight: FontWeight.w700),
    unselectedLabelStyle: AppFonts.jakarta(fontSize: AppSizes.navFont),
    items: const [
      BottomNavigationBarItem(icon: Icon(Icons.home_rounded), label: 'Home'),
      BottomNavigationBarItem(icon: Icon(Icons.shopping_cart_outlined), label: 'Order'),
      BottomNavigationBarItem(icon: Icon(Icons.receipt_long_outlined), label: 'Invoices'),
      BottomNavigationBarItem(icon: Icon(Icons.local_offer_outlined), label: 'Offers'),
      BottomNavigationBarItem(icon: Icon(Icons.support_agent_rounded), label: 'Support'),
    ]);
}
