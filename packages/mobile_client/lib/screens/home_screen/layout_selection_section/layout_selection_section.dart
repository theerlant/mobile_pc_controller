import 'package:flutter/material.dart';
import 'package:mobile_client/screens/home_screen/home_screen_const.dart';
import 'package:mobile_client/screens/home_screen/layout_selection_section/controller_layout_list.dart';
import 'package:phosphor_icons/phosphor_icons.dart';
import 'package:ui/ui.dart';

class LayoutSelectionSection extends StatelessWidget {
  const new({super.key});

  Widget _layoutList() {
    return Expanded(child: ControllerLayoutList());
  }

  Widget _sideMenu() {
    return SizedBox(width: rightContainerWidth);
  }

  // Widget _sideMenu() {
  //   return SizedBox(
  //     width: rightContainerWidth,
  //     child: Column(
  //       spacing: AppSpacings.paddingMedium,
  //       children: [
  //         OutlinedButton(
  //           onPressed: () {},
  //           child: Column(
  //             spacing: AppSpacings.paddingMedium,
  //             children: [
  //               Icon(PhosphorIconsRegular.pencil, size: 24.0),
  //               const LabelText.item("New Layout", textAlign: .center),
  //             ],
  //           ),
  //         ),
  //         OutlinedButton(
  //           onPressed: () {},
  //           child: Column(
  //             spacing: AppSpacings.paddingMedium,
  //             children: [
  //               Icon(PhosphorIconsRegular.downloadSimple, size: 24.0),
  //               const LabelText.item("Import Layout", textAlign: .center),
  //             ],
  //           ),
  //         ),
  //       ],
  //     ),
  //   );
  // }

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: AppSpacings.paddingMedium,
      children: [_layoutList(), _sideMenu()],
    );
  }
}
