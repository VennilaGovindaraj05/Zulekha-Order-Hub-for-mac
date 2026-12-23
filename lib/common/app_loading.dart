import 'package:flutter/material.dart';

class AppSkeleton extends StatefulWidget {
  const AppSkeleton({super.key, required this.width, required this.height});
  final double width, height;
  @override
  State<AppSkeleton> createState() => AppSkeletonState();
}
class AppSkeletonState extends State<AppSkeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 850))..repeat(reverse: true);
  }
  @override
  void dispose() { _controller.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: .45, end: 1).animate(_controller),
      child: Container(width: widget.width, height: widget.height, decoration: BoxDecoration(color: const Color(0xFFE5DDE2), borderRadius: BorderRadius.circular(10))),
    );
  }
}


