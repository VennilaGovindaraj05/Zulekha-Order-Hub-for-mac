import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:zulekha_food_app_v2/common/app_colour.dart';
import 'package:zulekha_food_app_v2/common/app_sizes.dart';
import 'package:zulekha_food_app_v2/common/app_font.dart';

class AppHeader extends AppBar {
  static const logoAsset =
      'assets/images/zulekha_header_logo.png';

  AppHeader({
    super.key,
    super.title,
    super.leading,
    super.actions,
    Color? backgroundColor,
    Color? foregroundColor,
    double? elevation,
    double? toolbarHeight,
    super.titleSpacing,
    Color? surfaceTintColor,
    SystemUiOverlayStyle? systemOverlayStyle,
    super.automaticallyImplyLeading,
    super.centerTitle,
    super.leadingWidth,
    super.bottom,
  }) : super(
          backgroundColor: backgroundColor == AppColors.primary
              ? AppColors.header
              : backgroundColor ?? AppColors.header,
          foregroundColor: foregroundColor ?? Colors.white,
          elevation: elevation ?? 0,
          toolbarHeight: toolbarHeight ?? AppSizes.header,
          surfaceTintColor:
              surfaceTintColor ?? Colors.transparent,
          systemOverlayStyle: systemOverlayStyle ??
              ((foregroundColor == Colors.white ||
                      foregroundColor == null)
                  ? SystemUiOverlayStyle.light
                  : SystemUiOverlayStyle.dark),
          titleTextStyle: AppFonts.jakarta(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: foregroundColor ?? Colors.white,
          ),
        );
}