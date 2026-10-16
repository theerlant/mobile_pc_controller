import 'package:desktop_client/main.dart';
import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:ui/ui.dart';

class DeviceName extends StatefulWidget {
  final AppRootProvider? provider;

  const DeviceName({super.key, this.provider});

  @override
  State<DeviceName> createState() => _DeviceNameState();
}

class _DeviceNameState extends State<DeviceName> {
  bool _editMode = false;

  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _enterEditMode(String currentName) {
    _controller.text = currentName;
    _controller.selection = TextSelection.collapsed(
      offset: _controller.text.length,
    );
    setState(() {
      _editMode = true;
    });
  }

  void _exitEditMode() {
    setState(() {
      _editMode = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = widget.provider ?? AppRootProvider.of(context);

    if (provider == null) return const SizedBox.shrink();

    // [Client] is a [ChangeNotifier]: rebuild on rename. The
    // [AppRootProvider] itself only notifies when the client *instance*
    // changes, so listening to it alone would not refresh the name.
    return ListenableBuilder(
      listenable: provider.client,
      builder: (context, _) {
        final deviceName = provider.client.deviceName;

        // Discarded edits (cancel) must not linger: while displaying, the
        // field always mirrors the live name.
        if (!_editMode && _controller.text != deviceName) {
          _controller.text = deviceName;
        }

        return AppCard.padded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacings.paddingMedium,
            children: [
              const LabelText.section("DEVICE NAME"),
              Row(
                spacing: AppSpacings.paddingMedium,
                children: [
                  Expanded(
                    child: Container(
                      decoration: AppBorders.field,
                      padding:
                          AppSpacings.edgeInsetsSymmetricMediumRegular,
                      child: TextField(
                        controller: _controller,
                        readOnly: !_editMode,
                        autofocus: _editMode,
                        showCursor: _editMode,
                        enableInteractiveSelection: _editMode,
                        mouseCursor: _editMode
                            ? SystemMouseCursors.text
                            : SystemMouseCursors.click,
                        style: AppTextStyles.deviceName,
                        strutStyle: AppTextStyles.deviceNameStrut,
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.zero,
                        ),
                        // Tapping the displayed name enters edit mode. The tap
                        // already gives the (read-only) field focus, so flipping
                        // to editable keeps focus and raises the cursor.
                        onTap: () {
                          if (!_editMode) _enterEditMode(deviceName);
                        },
                        onSubmitted: (updated) {
                          final name = updated.trim();
                          if (name.isNotEmpty) {
                            provider.client.deviceName = name;
                          }
                          _exitEditMode();
                        },
                      ),
                    ),
                  ),
                  if (_editMode) ...[
                    IconButton(
                      onPressed: () {
                        final name = _controller.text.trim();
                        if (name.isNotEmpty) {
                          provider.client.deviceName = name;
                        }
                        _exitEditMode();
                      },
                      icon: const Icon(
                        PhosphorIconsBold.check,
                        color: AppColors.success,
                      ),
                      tooltip: "Save",
                    ),
                    IconButton(
                      onPressed: _exitEditMode,
                      icon: const Icon(
                        PhosphorIconsBold.x,
                        color: AppColors.danger,
                      ),
                      tooltip: "Cancel",
                    ),
                  ] else
                    IconButton(
                      onPressed: () => _enterEditMode(deviceName),
                      icon: const Icon(PhosphorIconsRegular.pencilSimple),
                      tooltip: "Rename",
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
