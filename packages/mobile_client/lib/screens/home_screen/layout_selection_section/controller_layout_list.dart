import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_client/app/v1_override.dart';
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
  Widget _layoutsList(
    BuildContext context,
    LayoutsController controller,
    LayoutsReady readyState,
  ) {
    return ListView.separated(
      scrollDirection: .vertical,
      padding:
          AppSpacings.edgeInsetsMedium +
          const EdgeInsets.only(bottom: AppSpacings.paddingMedium),
      itemCount: readyState.layouts.length,
      itemBuilder: (context, index) {
        final layout = readyState.layouts[index];
        final defaultLayout = readyState.defaultLayout;

        return SizedBox(
          height: 80.0,
          key: ValueKey(layout.id),
          child: _ControllerLayoutEntry(
            controller,
            layout,
            isDefault: defaultLayout?.id == layout.id,
            orientation: .landscape,
            // orientation defaults to .portrait
          ),
        );
      },
      separatorBuilder: (context, index) =>
          SizedBox.square(dimension: AppSpacings.paddingMedium),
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
      height: double.infinity,
      width: double.infinity,
      child: ClipRRect(
        borderRadius: AppBorders.radiusLarge,
        // Wrap your content in a LayoutBuilder
        child: switch (layoutController.state) {
          LayoutsReady readyState => _layoutsList(
            context,
            layoutController,
            readyState,
          ),
          LayoutsFailed failedState => _layoutsFailed(failedState),
          _ => const CircularProgressIndicator.adaptive(),
        },
      ),
    );
  }
}

class _ControllerLayoutEntry extends StatelessWidget {
  const new(
    this.controller,
    this.layout, {
    this.isDefault = false,
    this.orientation = .portrait,
  });

  final LayoutsController controller;
  final ControlLayout layout;

  final bool isDefault;

  // Orientation of the widget entry
  final Orientation orientation;

  Widget _layoutIcon() => Icon(
    layout.icon?.data ?? PhosphorIconsRegular.gameController,
    size: orientation == .portrait ? 48.0 : 36.0,
  );

  Widget _layoutTitle() => SizedBox(
    child: BodyText(layout.name, softWrap: true, textAlign: TextAlign.center),
  );

  Widget _layoutAuthor() => layout.builtin
      ? LabelText.item("Built-in")
      : Column(
          crossAxisAlignment: .end,
          mainAxisAlignment: .center,
          children: [LabelText.item("By:"), LabelText.item(layout.author)],
        );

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
    if (!isVersion1) {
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
      width: double.infinity,
      height: double.infinity,
      padding: AppSpacings.edgeInsetsMedium,
      decoration: AppBorders.cardSurface.copyWith(
        borderRadius: AppBorders.radiusMedium,
      ),
      child: orientation == .portrait
          ? Stack(
              children: [
                Column(
                  spacing: AppSpacings.paddingSmall,
                  mainAxisSize: .max,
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
            )
          : Row(
              children: [
                const SizedBox(width: AppSpacings.gapSmall),
                _layoutIcon(),
                const SizedBox(width: AppSpacings.paddingLarge),
                AnimatedSize(
                  alignment: .topCenter,
                  duration: Durations.short2,
                  child: Column(
                    crossAxisAlignment: .start,
                    mainAxisAlignment: .center,
                    mainAxisSize: .min,
                    children: [
                      _layoutTitle(),
                      isDefault ? LabelText.item("Default") : SizedBox.shrink(),
                    ],
                  ),
                ),
                Spacer(),
                _layoutAuthor(),
                const SizedBox(width: AppSpacings.paddingXLarge),
                FilledButton.tonal(
                  onPressed: () => context.go("/controller/${layout.id}"),
                  style: ButtonStyle(
                    shape: WidgetStateOutlinedBorder.resolveWith(
                      (_) => const RoundedRectangleBorder(
                        borderRadius: AppBorders.radiusSmall,
                      ),
                    ),
                  ),
                  child: Center(
                    child: BodyText("Play", color: AppColors.surface),
                  ),
                ),
                const SizedBox(width: AppSpacings.paddingMedium),
                _optionButtonBuilder(),
              ],
            ),
    );
  }
}
