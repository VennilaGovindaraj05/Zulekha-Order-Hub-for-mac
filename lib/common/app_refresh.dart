import 'package:flutter/material.dart';
import 'package:zulekha_food_app_v2/common/app_colour.dart';
class AppRefresh extends StatelessWidget {
  const AppRefresh({super.key, required this.onRefresh, required this.child, this.color = AppColors.primary});
  final Future<void> Function() onRefresh;
  final Widget child;
  final Color color;
  @override
  Widget build(BuildContext context) => RefreshIndicator(onRefresh: onRefresh, color: color,
    child: ScrollConfiguration(behavior: ScrollConfiguration.of(context).copyWith(overscroll: false), child: child));
}
