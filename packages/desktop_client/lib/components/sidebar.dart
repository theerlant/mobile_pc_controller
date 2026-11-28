import 'package:ui/ui.dart';
import 'package:flutter/material.dart';
import 'package:phosphor_icons/phosphor_icons.dart';

class Sidebar extends StatelessWidget {
  const new({super.key, this.flex});

  final int? flex;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: double.infinity,
      padding: AppSpacings.edgeInsetsMedium,
      child: Column(
        spacing: AppSpacings.paddingMedium,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          sidebarButton(
            "Home",
            onPressed: () {},
            icon: PhosphorIconsRegular.house,
            active: true,
          ),
          sidebarButton(
            "Settings",
            onPressed: () {},
            icon: PhosphorIconsRegular.gearSix,
          ),
          sidebarButton(
            "Test Input",
            onPressed: () {},
            icon: PhosphorIconsRegular.gameController,
          ),
          sidebarButton(
            "Guide",
            onPressed: () {},
            icon: PhosphorIconsRegular.question,
          ),
          Spacer(),
          sidebarButton(
            "Support",
            onPressed: () {},
            icon: PhosphorIconsRegular.coffee,
          ),
          sidebarButton(
            "About",
            onPressed: () {},
            icon: PhosphorIconsRegular.info,
          ),
        ],
      ),
    );
  }
}

Widget sidebarButton(
  String label, {
  required void Function() onPressed,
  bool active = false,
  required IconData icon,
}) {
  const pad = EdgeInsets.symmetric(
    vertical: AppSpacings.paddingMedium,
    horizontal: AppSpacings.paddingSmall,
  );

  final child = SizedBox(
    width: double.infinity,
    child: Padding(
      padding: pad,
      child: Column(
        spacing: AppSpacings.paddingMedium,
        mainAxisSize: MainAxisSize.max,
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(icon, size: 28.0),
          LabelText.detail(label, textAlign: .center),
        ],
      ),
    ),
  );

  return active
      ? Container(
          decoration: BoxDecoration(
            color: AppColors.surfaceBrighter,
            borderRadius: AppBorders.radiusMedium,
            border: AppBorders.cardBorder,
          ),
          child: child,
        )
      : TextButton(
          onPressed: onPressed,
          style: TextButton.styleFrom(
            // Fill the full Column width (given by the widest item via
            // CrossAxisAlignment.stretch) and left-align the content so
            // short labels still get a full-width InkWell overlay.
            alignment: Alignment.centerLeft,
          ),
          child: child,
        );
}
