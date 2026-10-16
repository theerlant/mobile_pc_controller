import 'package:ui/ui.dart';
import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

class Sidebar extends StatelessWidget {
  const new({super.key, this.flex});

  final int? flex;

  @override
  Widget build(BuildContext context) {
    final expanded = MediaQuery.sizeOf(context).width > 1100;

    final child = Container(
      height: double.infinity,
      padding: AppSpacings.edgeInsetsLarge,
      child: Column(
        spacing: AppSpacings.paddingMedium,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          responsiveSidebarButton(
            "Settings",
            onPressed: () {},
            icon: PhosphorIconsRegular.gearSix,
            expanded: expanded,
          ),
          responsiveSidebarButton(
            "Test Input",
            onPressed: () {},
            icon: PhosphorIconsRegular.gameController,
            expanded: expanded,
          ),
          responsiveSidebarButton(
            "Guide",
            onPressed: () {},
            icon: PhosphorIconsRegular.question,
            expanded: expanded,
          ),
          Spacer(),
          responsiveSidebarButton(
            "Support",
            onPressed: () {},
            icon: PhosphorIconsRegular.coffee,
            expanded: expanded,
          ),
          responsiveSidebarButton(
            "About",
            onPressed: () {},
            icon: PhosphorIconsRegular.info,
            expanded: expanded,
          ),
        ],
      ),
    );

    return (flex != null && flex! > 0 && expanded)
        ? Flexible(flex: flex!, fit: FlexFit.tight, child: child)
        : SizedBox(width: expanded ? 250 : null, child: child);
  }
}

Widget responsiveSidebarButton(
  String label, {
  required void Function() onPressed,
  required IconData icon,
  bool expanded = false,
}) {
  return expanded
      ? SizedBox(
          width: double.infinity,
          child: TextButton(
            onPressed: onPressed,
            style: TextButton.styleFrom(
              // Fill the full Column width (given by the widest item via
              // CrossAxisAlignment.stretch) and left-align the content so
              // short labels still get a full-width InkWell overlay.
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.symmetric(
                vertical: AppSpacings.paddingLarge,
                horizontal: AppSpacings.paddingMedium,
              ),
            ),
            child: Row(
              spacing: AppSpacings.paddingMedium,
              mainAxisSize: MainAxisSize.max,
              mainAxisAlignment: MainAxisAlignment.start,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Icon(icon, size: 28.0),
                BodyText(label),
              ],
            ),
          ),
        )
      : PositionedTooltip(
          label,
          child: IconButton(
            onPressed: onPressed,
            icon: Icon(icon),
            iconSize: 28.0,
          ),
        );
}
