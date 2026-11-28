import 'package:desktop_client/components/sidebar.dart';
import 'package:flutter/material.dart';
import 'package:ui/ui.dart';

class WindowShell extends StatelessWidget {
  final Widget child;

  const new({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(width: 120.0, child: Sidebar(flex: 1)),
        Expanded(
          flex: 5,
          child: Container(
            width: double.infinity,
            height: double.infinity,
            decoration: AppBorders.cardSurface.copyWith(
              color: AppColors.background,
              borderRadius: BorderRadius.only(
                topLeft: AppBorders.radiusLarge.topLeft,
              ),
              border: BoxBorder.fromLTRB(
                top: AppBorders.cardBorderSide,
                left: AppBorders.cardBorderSide,
              ),
            ),
            child: child,
          ),
        ),
      ],
    );
  }
}
