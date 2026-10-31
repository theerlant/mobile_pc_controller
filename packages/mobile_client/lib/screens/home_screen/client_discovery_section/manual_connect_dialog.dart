import 'package:core/udp/udp_socket.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphor_icons/phosphor_icons.dart';
import 'package:ui/ui.dart';

typedef ManualConnectInput = ({String host, int port});

Future<ManualConnectInput?> showManualConnectDialog(BuildContext context) {
  return showAdaptiveDialog<ManualConnectInput>(
    context: context,
    builder: (_) => const _ManualConnectDialog(),
  );
}

class _ManualConnectDialog extends StatefulWidget {
  const _ManualConnectDialog();

  @override
  State<_ManualConnectDialog> createState() => _ManualConnectDialogState();
}

class _ManualConnectDialogState extends State<_ManualConnectDialog> {
  final _hostController = TextEditingController();
  final _portController = TextEditingController(text: '$defaultDesktopPort');
  String? _error;

  @override
  void dispose() {
    _hostController.dispose();
    _portController.dispose();
    super.dispose();
  }

  void _submit() {
    final host = _hostController.text.trim();
    final port = int.tryParse(_portController.text.trim());

    if (host.isEmpty) {
      setState(() => _error = 'Enter an IP address or host name');
      return;
    }
    if (port == null || port < 1 || port > 65535) {
      setState(() => _error = 'Port must be between 1 and 65535');
      return;
    }

    Navigator.of(context).pop((host: host, port: port));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog.adaptive(
      title: BodyText.title("Connect manually"),
      icon: Icon(PhosphorIconsRegular.textbox),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacings.paddingMedium,
        children: [
          TextField(
            controller: _hostController,
            autofocus: true,
            decoration: InputDecoration(
              label: LabelText.item("IP address or host name"),
            ),
            textInputAction: TextInputAction.next,
          ),
          TextField(
            controller: _portController,
            decoration: InputDecoration(label: LabelText.item("Port")),
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onSubmitted: (_) => _submit(),
          ),
          if (_error != null) LabelText.item(_error!, color: AppColors.danger),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const LabelText.item("CANCEL"),
        ),
        FilledButton(
          onPressed: _submit,
          child: const LabelText.item("CONNECT"),
        ),
      ],
    );
  }
}
