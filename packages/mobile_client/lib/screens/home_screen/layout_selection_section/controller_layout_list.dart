import 'package:flutter/material.dart';
import 'package:phosphor_icons/phosphor_icons.dart';
import 'package:ui/ui.dart';

class ControllerLayoutList extends StatefulWidget {
  const new({super.key});

  @override
  State<ControllerLayoutList> createState() => _ControllerLayoutListState();
}

class _ControllerLayoutListState extends State<ControllerLayoutList> {
  final _controller = ScrollController();

  @override
  Widget build(BuildContext context) {
    return AppCard(
      variant: AppCardVariant.darker,
      child: ClipRRect(
        borderRadius: AppBorders.radiusLarge,
        child: Scrollbar(
          controller: _controller,
          scrollbarOrientation: .bottom,
          thumbVisibility: true,
          trackVisibility: true,
          thickness: 4.0,
          interactive: true,
          child: ListView.separated(
            controller: _controller,
            scrollDirection: .horizontal,
            padding:
                AppSpacings.edgeInsetsMedium +
                const EdgeInsets.only(bottom: AppSpacings.paddingMedium),
            itemCount: 5,
            itemBuilder: (context, index) => _ControllerLayoutEntry(
              icon: PhosphorIconsRegular.gameController,
              name: "Xbox Controller",
              builtIn: (index < 3),
              isDefault: (index == 0),
            ),
            separatorBuilder: (context, index) =>
                const SizedBox(width: AppSpacings.paddingMedium),
          ),
        ),
      ),
    );
  }
}

class _ControllerLayoutEntry extends StatelessWidget {
  const new({
    super.key,
    required this.icon,
    required this.name,
    this.author = "Default",
    this.builtIn = true,
    this.isDefault = false,
  });

  final IconData icon;
  final String name;

  /// Not displayed if its a built-in preset
  final String author;
  final bool builtIn;

  final bool isDefault;

  Widget _layoutIcon() => Icon(icon, size: 36.0);

  Widget _layoutTitle() => SizedBox(
    width: 110.0,
    child: BodyText(name, softWrap: true, textAlign: TextAlign.center),
  );

  Widget _layoutAuthor() =>
      LabelText.item(builtIn ? "Built-in" : "by: $author");

  Widget _optionButtonBuilder() {
    final List<Widget> menuChildren = List.empty(growable: true);

    if (!isDefault) {
      menuChildren.add(
        MenuItemButton(onPressed: () {}, child: Text("Set as Default")),
      );
    }

    if (!builtIn) {
      menuChildren.add(MenuItemButton(onPressed: () {}, child: Text("Edit")));
    }

    menuChildren.add(MenuItemButton(onPressed: () {}, child: Text("Clone")));

    if (!builtIn) {
      menuChildren.add(
        MenuItemButton(
          onPressed: () {},
          child: Text("Delete", style: AppTextStyles.error),
        ),
      );
    }

    return MenuAnchor(
      menuChildren: menuChildren,
      animated: true,
      builder: (context, controller, child) => OutlinedButton(
        onPressed: () {
          if (controller.isOpen) {
            controller.close();
          } else {
            controller.open();
          }
        },
        style: OutlinedButton.styleFrom(
          padding: AppSpacings.edgeInsetsSmall,
          shape: const RoundedRectangleBorder(
            borderRadius: AppBorders.radiusSmall,
          ),
        ),
        child: SizedBox(
          height: double.infinity,
          child: Center(
            child: Icon(PhosphorIconsRegular.dotsThreeVertical, size: 28.0),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 210.0,
      padding: AppSpacings.edgeInsetsMedium,
      decoration: AppBorders.cardSurface.copyWith(
        borderRadius: AppBorders.radiusMedium,
      ),
      child: Stack(
        children: [
          Column(
            spacing: AppSpacings.paddingSmall,
            children: [
              Expanded(flex: 2, child: _layoutIcon()),
              Expanded(child: _layoutTitle()),
              Expanded(child: _layoutAuthor()),
              SizedBox(
                height: 48.0,
                child: Row(
                  spacing: AppSpacings.paddingSmall,
                  children: [
                    Expanded(
                      child: FilledButton.tonal(
                        onPressed: () {},
                        style: ButtonStyle(
                          shape: WidgetStateOutlinedBorder.resolveWith(
                            (_) => const RoundedRectangleBorder(
                              borderRadius: AppBorders.radiusSmall,
                            ),
                          ),
                        ),
                        child: SizedBox.expand(
                          child: Center(
                            child: BodyText(
                              "Play",
                              color: AppColors.surface,
                            ),
                          ),
                        ),
                      ),
                    ),
                    _optionButtonBuilder(),
                  ],
                ),
              ),
            ],
          ),
          isDefault
              ? Positioned(
                  top: 0,
                  right: 0,
                  child: LabelText.item("Default"),
                )
              : SizedBox.shrink(),
        ],
      ),
    );
  }
}
