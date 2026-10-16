import 'package:flutter/material.dart';
import 'package:ui/ui.dart';
import 'package:window_manager/window_manager.dart';

class WindowTitlebar extends StatelessWidget implements PreferredSizeWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return WindowCaption(
      backgroundColor: AppColors.surface,
      brightness: Brightness.dark,
      title: const LabelText.section('Absolute PCController Client'),
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(48.0);
}
