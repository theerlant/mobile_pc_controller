import 'package:flutter/material.dart';
import 'package:mobile_client/components/control_icon_data.dart';
import 'package:mobile_client/controller/layouts/layouts_controller.dart';
import 'package:mobile_client/controller/layouts/layouts_state.dart';
import 'package:mobile_client/domain/layouts/entities/control_layout.dart';
import 'package:mobile_client/domain/layouts/layouts_scope.dart';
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
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _layoutsList(LayoutsController controller, LayoutsReady readyState) {
    return Scrollbar(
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
        itemCount: readyState.layouts.length,
        itemBuilder: (context, index) {
          final layout = readyState.layouts[index];
          final defaultLayout = readyState.defaultLayout;

          return _ControllerLayoutEntry(
            controller,
            layout,
            isDefault: defaultLayout?.id == layout.id,
          );
        },
        separatorBuilder: (context, index) =>
            const SizedBox(width: AppSpacings.paddingMedium),
      ),
    );
  }

  Widget _layoutsFailed(LayoutsFailed failedState) {
    return Center(child: Text(failedState.message));
  }

  @override
  Widget build(BuildContext context) {
    final layoutController = LayoutsScope.of(context);

    return AppCard(
      variant: AppCardVariant.darker,
      child: ClipRRect(
        borderRadius: AppBorders.radiusLarge,
        child: switch (layoutController.state) {
          LayoutsReady readyState => _layoutsList(layoutController, readyState),
          LayoutsFailed failedState => _layoutsFailed(failedState),
          _ => CircularProgressIndicator.adaptive(),
        },
      ),
    );
  }
}

class _ControllerLayoutEntry extends StatelessWidget {
  const new(this.controller, this.layout, {this.isDefault = false});

  final LayoutsController controller;
  final ControlLayout layout;

  final bool isDefault;

  Widget _layoutIcon() => Icon(
    layout.icon?.data ?? PhosphorIconsRegular.gameController,
    size: 36.0,
  );

  Widget _layoutTitle() => SizedBox(
    width: 110.0,
    child: BodyText(layout.name, softWrap: true, textAlign: TextAlign.center),
  );

  Widget _layoutAuthor() =>
      LabelText.item(layout.builtin ? "Built-in" : "by: ${layout.author}");

  Widget _optionButtonBuilder() {
    final List<Widget> menuChildren = List.empty(growable: true);

    // Button to set default
    if (!isDefault) {
      menuChildren.add(
        MenuItemButton(
          onPressed: () {
            controller.setDefault(layout);
          },
          child: Text("Set as Default"),
        ),
      );
    }

    // Button to open edit mode screen
    if (!layout.builtin) {
      menuChildren.add(MenuItemButton(onPressed: () {}, child: Text("Edit")));
    }

    // Button to duplicate the layout
    menuChildren.add(
      MenuItemButton(
        onPressed: () {
          controller.duplicate(layout);
        },
        child: Text("Clone"),
      ),
    );

    if (!layout.builtin) {
      menuChildren.add(
        MenuItemButton(
          onPressed: () {
            controller.delete(layout);
          },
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
                            child: BodyText("Play", color: AppColors.surface),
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
              ? Positioned(top: 0, right: 0, child: LabelText.item("Default"))
              : SizedBox.shrink(),
        ],
      ),
    );
  }
}
